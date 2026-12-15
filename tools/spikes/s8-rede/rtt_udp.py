#!/usr/bin/env python3
"""Ida e volta de UDP cru entre dois aparelhos, sem o app (diagnostico da medicao das duas pontas).

    python3 rtt_udp.py eco  <difusao> <duracao_s>
    python3 rtt_udp.py ping <difusao> <ip_unicast_do_outro> <n>

`ping` manda `n` datagramas por difusao (via b) e `n` por unicast (via u), um por
segundo, e mede o tempo ate a resposta do `eco` do outro lado. A resposta do `eco`
volta pela mesma via: difusao para `b`, unicast ao remetente para `u`.
"""
import socket
import statistics
import sys
import time

PORTA = 40485
modo, difusao = sys.argv[1], sys.argv[2]

# Excecao consciente ao gate (o achado comeca nesta linha e termina no bind abaixo):
# este e um diagnostico manual, de segundos, numa LAN de teste, e a pergunta que ele
# responde e se o datagrama de DIFUSAO chega; receber difusao exige escutar em todas
# as interfaces (no Windows nem o endereco de difusao serve). Nao e servico do app
# nem roda em CI. A supressao e so desta regra.
s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)  # nosemgrep: python.lang.security.audit.network.bind.avoid-bind-to-all-interfaces
s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
if hasattr(socket, "SO_REUSEPORT"):
    s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEPORT, 1)
s.setsockopt(socket.SOL_SOCKET, socket.SO_BROADCAST, 1)
s.bind(("", PORTA))

if modo == "eco":
    fim = time.time() + float(sys.argv[3])
    vistos = 0
    s.settimeout(1.0)
    while time.time() < fim:
        try:
            dado, de = s.recvfrom(256)
        except socket.timeout:
            continue
        p = dado.decode(errors="ignore").split("|")
        if len(p) == 4 and p[0] == "rtt" and p[1] == "ping":
            vistos += 1
            destino = (difusao, PORTA) if p[2] == "b" else (de[0], PORTA)
            s.sendto(("rtt|pong|%s|%s" % (p[2], p[3])).encode(), destino)
    print("eco: %d pings respondidos" % vistos)
    sys.exit(0)

alvo_u, n = sys.argv[3], int(sys.argv[4])
for via, destino in (("b", difusao), ("u", alvo_u)):
    rtts = []
    for i in range(n):
        t0 = time.perf_counter()
        s.sendto(("rtt|ping|%s|%d" % (via, i)).encode(), (destino, PORTA))
        esperado = "rtt|pong|%s|%d" % (via, i)
        while True:
            resta = 1.0 - (time.perf_counter() - t0)
            if resta <= 0:
                break
            s.settimeout(resta)
            try:
                dado, _ = s.recvfrom(256)
            except socket.timeout:
                break
            if dado.decode(errors="ignore") == esperado:
                rtts.append((time.perf_counter() - t0) * 1000)
                break
        resto = 1.0 - (time.perf_counter() - t0)
        if resto > 0:
            time.sleep(resto)
    rtts.sort()
    if rtts:
        p95 = rtts[round((len(rtts) - 1) * 0.95)]
        print("RTT-CRU ping via=%s recebidos=%d/%d min=%.1f ms mediana=%.1f ms p95=%.1f ms max=%.1f ms"
              % (via, len(rtts), n, rtts[0], statistics.median(rtts), p95, rtts[-1]))
    else:
        print("RTT-CRU ping via=%s recebidos=0/%d" % (via, n))
