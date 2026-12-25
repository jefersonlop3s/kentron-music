import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  /// O pedido de tela acesa em vigor (E-016 F0.2); some se o app fechar.
  private var telaAcesa: NSObjectProtocol?

  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    RegisterGeneratedPlugins(registry: flutterViewController)

    let canal = FlutterMethodChannel(
      name: "kentron/nativo",
      binaryMessenger: flutterViewController.engine.binaryMessenger
    )
    canal.setMethodCallHandler { [weak self] call, result in
      guard call.method == "manterTelaAcesa" else {
        result(FlutterMethodNotImplemented)
        return
      }
      self?.manterTelaAcesa(call.arguments as? Bool ?? false)
      result(nil)
    }

    super.awakeFromNib()
  }

  private func manterTelaAcesa(_ acesa: Bool) {
    if let pedido = telaAcesa {
      ProcessInfo.processInfo.endActivity(pedido)
      telaAcesa = nil
    }
    if acesa {
      telaAcesa = ProcessInfo.processInfo.beginActivity(
        options: [.idleDisplaySleepDisabled, .idleSystemSleepDisabled],
        reason: "Cifra, ensaio ou projeção na tela"
      )
    }
  }
}
