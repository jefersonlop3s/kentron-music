#!/usr/bin/env python3
"""Sonda de rota UDP do spike S8 (ADR-0037): por que o unicast até a VM falhou?

Só biblioteca padrão. Não altera nada na máquina nem na rede: lê a tabela de
rotas e envia alguns datagramas de teste (`s8probe|<variante>|<n>`) à porta de
teste. Rode no terminal REAL do dono (a sandbox do agente não enxerga a rota).

    python3 sonda_udp.py [--alvo 192.168.6.240] [--porta 40485] [--n 3]

Cada variante imprime `ok` ou o errno do `sendto`. O que separa as hipóteses:

  H1  permissão de "Rede local" do macOS negada ao app responsável pelo
      processo → falha em TODAS as variantes locais (unicast, broadcast,
      multicast) e também no TCP para a rede local;
  H2  rota/ARP defeituosa → falha só no unicast; o `route get` e o `arp`
      mostram a interface/entrada estranha;
  H3  duas interfaces na mesma sub-rede → o unicast fixado na interface certa
      (`bound_if`) ou no IP certo (`bind_ip`) funciona e o simples falha.
"""
import argparse
import errno
import os
import platform
import socket
import subprocess
import sys

IP_BOUND_IF = 25  # <netinet/in.h> no macOS


def roda(cmd, timeout=8):
    try:
        r = subprocess.run(cmd, capture_output=True, text=True, timeout=timeout)
        return (r.stdout + r.stderr).strip()
    except Exception as e:  # noqa: BLE001 - diagnóstico: mostrar, não esconder
        return f"[erro ao rodar {cmd[0]}: {e}]"


def ancestrais():
    cadeia, pid = [], os.getpid()
    for _ in range(12):
        partes = roda(["ps", "-o", "ppid=,comm=", "-p", str(pid)]).split(None, 1)
        if len(partes) < 2 or not partes[0].isdigit():
            break
        cadeia.append(f"{pid}:{partes[1]}")
        if int(partes[0]) <= 1:
            break
        pid = int(partes[0])
    return cadeia


def interface_da_rota(alvo):
    for linha in roda(["route", "-n", "get", alvo]).splitlines():
        if "interface:" in linha:
            return linha.split(":", 1)[1].strip()
    return None


def ip_da_interface(iface):
    if not iface:
        return None
    saida = roda(["ipconfig", "getifaddr", iface])
    return saida if saida and saida[0].isdigit() else None


def erro(e):
    return errno.errorcode.get(e.errno, str(e.errno)) if e.errno else str(e)


def tenta(rotulo, fabrica, n):
    saidas = []
    for i in range(n):
        s = None
        try:
            s, enviar = fabrica(i)
            enviar()
            saidas.append("ok")
        except OSError as e:
            saidas.append(erro(e))
        finally:
            if s is not None:
                s.close()
    return rotulo, saidas


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--alvo", default="192.168.6.240")
    ap.add_argument("--porta", type=int, default=40485)
    ap.add_argument("--broadcast", default="192.168.6.255")
    ap.add_argument("--multicast", default="239.255.42.99")
    ap.add_argument("--tcp", type=int, default=22, help="porta TCP do alvo p/ testar a rede local")
    ap.add_argument("--n", type=int, default=3)
    a = ap.parse_args()
    destino = (a.alvo, a.porta)

    print("== contexto")
    print("sistema :", platform.platform())
    print("python  :", sys.version.split()[0], sys.executable)
    print("cadeia  :", " <- ".join(ancestrais()))
    iface = interface_da_rota(a.alvo)
    ip_local = ip_da_interface(iface)
    print("interface da rota:", iface, "| ip local:", ip_local)

    print("\n== rota e vizinhança (somente leitura)")
    print(roda(["route", "-n", "get", a.alvo]))
    print("--- arp:", roda(["arp", "-n", a.alvo]))
    print("--- interfaces com inet na mesma faixa:")
    for linha in roda(["ifconfig"]).splitlines():
        if linha and not linha[0].isspace():
            nome = linha.split(":")[0]
        elif "inet " in linha and a.alvo.rsplit(".", 1)[0] in linha:
            print("   ", nome, linha.strip())
    print("--- ping:", roda(["ping", "-c", "2", "-t", "3", a.alvo]).splitlines()[-2:])

    print("\n== envios (n=%d cada)" % a.n)

    def udp(i, variante, antes=None, ligado=False, alvo=destino, bcast=False, mcast=False):
        s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        if bcast:
            s.setsockopt(socket.SOL_SOCKET, socket.SO_BROADCAST, 1)
        if mcast:
            s.setsockopt(socket.IPPROTO_IP, socket.IP_MULTICAST_TTL, 1)
        if antes:
            antes(s)
        carga = f"s8probe|{variante}|{i}".encode()
        if ligado:
            s.connect(alvo)
            return s, lambda: s.send(carga)
        return s, lambda: s.sendto(carga, alvo)

    def amarra_ip(s):
        s.bind((ip_local, 0))

    def amarra_if(s):
        s.setsockopt(socket.IPPROTO_IP, IP_BOUND_IF, socket.if_nametoindex(iface))

    testes = [
        ("unicast", lambda i: udp(i, "unicast")),
        ("unicast_connect", lambda i: udp(i, "unicast_connect", ligado=True)),
    ]
    if ip_local:
        testes.append(("unicast_bind_ip", lambda i: udp(i, "unicast_bind_ip", antes=amarra_ip)))
    if iface and platform.system() == "Darwin":
        testes.append(("unicast_bound_if", lambda i: udp(i, "unicast_bound_if", antes=amarra_if)))
    testes += [
        ("broadcast", lambda i: udp(i, "broadcast", alvo=(a.broadcast, a.porta), bcast=True)),
        ("multicast", lambda i: udp(i, "multicast", alvo=(a.multicast, a.porta), mcast=True)),
    ]

    def tcp(i):
        s = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
        s.settimeout(3)
        return s, lambda: s.connect((a.alvo, a.tcp))

    testes.append((f"tcp_{a.tcp}", tcp))

    resumo = {}
    for rotulo, fab in testes:
        r, saidas = tenta(rotulo, fab, a.n)
        resumo[r] = saidas
        print(f"{r:18s} {' '.join(saidas)}")

    print("\n== resumo")
    for r, s in resumo.items():
        print(f"{r:18s} {'OK' if all(x == 'ok' for x in s) else 'FALHA: ' + ','.join(sorted(set(s) - {'ok'}))}")
    print("\nconfira na VM quais variantes chegaram (escuta_udp.ps1): enviar sem erro nao prova entrega.")


if __name__ == "__main__":
    main()
