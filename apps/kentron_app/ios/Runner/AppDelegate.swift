import Flutter
import UIKit
import Contacts
import ContactsUI
import EventKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var nativo: KentronNativo?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let canal = FlutterMethodChannel(
      name: "kentron/nativo",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    let nativo = KentronNativo()
    self.nativo = nativo
    canal.setMethodCallHandler { [weak nativo] call, result in
      nativo?.tratar(call: call, result: result)
    }
  }
}

private final class KentronNativo: NSObject, CNContactPickerDelegate {
  private let loja = EKEventStore()

  func tratar(call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "escolherContato":
      escolherContato(result: result)
    case "adicionarAoCalendario":
      adicionarAoCalendario(call: call, result: result)
    case "manterTelaAcesa":
      UIApplication.shared.isIdleTimerDisabled = call.arguments as? Bool ?? false
      result(nil)
    case "consumirIcsRecebido":
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func topo(_ base: UIViewController? = nil) -> UIViewController? {
    var raiz = base
    if raiz == nil {
      let cena = UIApplication.shared.connectedScenes
        .compactMap { $0 as? UIWindowScene }
        .first { $0.activationState == .foregroundActive }
      raiz = cena?.windows.first(where: { $0.isKeyWindow })?.rootViewController
        ?? cena?.windows.first?.rootViewController
    }
    var atual = raiz
    while let apresentado = atual?.presentedViewController {
      atual = apresentado
    }
    return atual
  }

  private func escolherContato(result: @escaping FlutterResult) {
    DispatchQueue.main.async {
      guard let topo = self.topo() else {
        result(FlutterError(code: "contato", message: "sem tela ativa", details: nil))
        return
      }
      self.ultimoPicker = result
      let picker = CNContactPickerViewController()
      picker.predicateForEnablingContact = NSPredicate(format: "phoneNumbers.@count > 0 OR emailAddresses.@count > 0")
      picker.delegate = self
      picker.modalPresentationStyle = .formSheet
      topo.present(picker, animated: true)
    }
  }

  func contactPicker(_ picker: CNContactPickerViewController, didSelect contact: CNContact) {
    picker.dismiss(animated: true)
    let nome = CNContactFormatter.string(from: contact, style: .fullName)
      ?? "\(contact.givenName) \(contact.familyName)".trimmingCharacters(in: .whitespacesAndNewlines)
    let telefones = contact.phoneNumbers.map { $0.value.stringValue }
    let emails = contact.emailAddresses.map { $0.value as String }
    let ultimo = self.ultimoPicker
    self.ultimoPicker = nil
    ultimo?(["nome": nome, "telefones": telefones, "emails": emails])
  }

  func contactPickerDidCancel(_ picker: CNContactPickerViewController) {
    picker.dismiss(animated: true)
    let ultimo = self.ultimoPicker
    self.ultimoPicker = nil
    ultimo?(nil)
  }

  private var ultimoPicker: FlutterResult?

  func adicionarAoCalendario(call: FlutterMethodCall, result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any] ?? [:]
    let titulo = args["titulo"] as? String ?? ""
    let descricao = args["descricao"] as? String ?? ""
    let diaInteiro = args["diaInteiro"] as? Bool ?? false
    let inicioMs = args["inicioMs"] as? NSNumber
    let fimMs = args["fimMs"] as? NSNumber
    let salvar: (Bool) -> Void = { granted in
      DispatchQueue.main.async {
        guard granted else {
          result(FlutterError(code: "calendario", message: "permissão de calendário negada", details: nil))
          return
        }
        let evento = EKEvent(eventStore: self.loja)
        evento.title = titulo
        evento.notes = descricao
        evento.isAllDay = diaInteiro
        if let inicio = inicioMs?.doubleValue {
          evento.startDate = Date(timeIntervalSince1970: inicio / 1000.0)
        } else {
          evento.startDate = Date()
        }
        if let fim = fimMs?.doubleValue {
          evento.endDate = Date(timeIntervalSince1970: fim / 1000.0)
        } else {
          evento.endDate = evento.startDate.addingTimeInterval(3600)
        }
        evento.calendar = self.loja.defaultCalendarForNewEvents
        do {
          try self.loja.save(evento, span: .thisEvent)
          result(true)
        } catch {
          result(FlutterError(code: "calendario", message: error.localizedDescription, details: nil))
        }
      }
    }
    if #available(iOS 17.0, *) {
      loja.requestFullAccessToEvents { granted, _ in salvar(granted) }
    } else {
      loja.requestAccess(to: .event) { granted, _ in salvar(granted) }
    }
  }
}
