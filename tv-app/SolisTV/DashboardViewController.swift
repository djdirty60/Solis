import UIKit

/// Toont het Solis-dashboard van de Homey en stuurt elke knop van de afstandsbediening
/// door naar de pagina (window.tvKey). De pagina kiest zelf de dichtstbijzijnde knop of het tabje.
final class DashboardViewController: UIViewController {
    private var web: UIView?
    private let hint = UILabel()
    private let addressKey = "solisAddress"
    private var menuConsumed = false

    private var address: String {
        get { UserDefaults.standard.string(forKey: addressKey) ?? "" }
        set { UserDefaults.standard.set(newValue, forKey: addressKey) }
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(red: 0.12, green: 0.13, blue: 0.16, alpha: 1)

        // UIWebView is op tvOS niet officieel, maar wel aanwezig; we maken hem via zijn naam aan
        if let cls = NSClassFromString("UIWebView") as? UIView.Type {
            let w = cls.init(frame: view.bounds)
            w.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            w.isUserInteractionEnabled = false   // alle knoppen gaan via deze app naar de pagina
            w.setValue(false, forKey: "opaque")
            w.backgroundColor = .clear
            view.addSubview(w)
            web = w
        }

        hint.textColor = UIColor(white: 0.75, alpha: 1)
        hint.font = UIFont.systemFont(ofSize: 30)
        hint.textAlignment = .center
        hint.numberOfLines = 0
        hint.frame = view.bounds.insetBy(dx: 200, dy: 300)
        hint.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        hint.text = web == nil ? "Deze Apple TV kan geen webpagina's tonen." : "Dashboard laden…"
        view.addSubview(hint)

        for d: UISwipeGestureRecognizer.Direction in [.left, .right, .up, .down] {
            let g = UISwipeGestureRecognizer(target: self, action: #selector(swiped(_:)))
            g.direction = d
            view.addGestureRecognizer(g)
        }
        let lp = UILongPressGestureRecognizer(target: self, action: #selector(askAddress))
        lp.allowedPressTypes = [NSNumber(value: UIPress.PressType.playPause.rawValue)]
        lp.minimumPressDuration = 1.2
        view.addGestureRecognizer(lp)

        UIApplication.shared.isIdleTimerDisabled = false
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        if address.isEmpty { askAddress() } else { load() }
    }

    // MARK: laden

    private func load() {
        guard let w = web else { return }
        var a = address.trimmingCharacters(in: .whitespaces)
        if !a.hasPrefix("http") { a = "http://" + a }
        if !a.contains(":", after: 7) { a += ":8765" }
        guard let url = URL(string: a) else { hint.text = "Ongeldig adres: \(address)"; return }
        hint.text = "Dashboard laden van \(url.host ?? "")…\n\nLang op ⏯ drukken om het adres te wijzigen."
        let req = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
        w.perform(NSSelectorFromString("loadRequest:"), with: req as NSURLRequest)
        DispatchQueue.main.asyncAfter(deadline: .now() + 6) { [weak self] in self?.checkLoaded() }
    }

    private func checkLoaded() {
        let ok = js("document.readyState==='complete'&&!!document.body&&document.body.children.length>0?'1':'0'") == "1"
        hint.isHidden = ok
        if !ok { hint.text = "Het dashboard reageert niet op \(address).\nStaat de app Solis Dashboard aan op je Homey?\n\nLang op ⏯ drukken om het adres te wijzigen."; hint.isHidden = false
            DispatchQueue.main.asyncAfter(deadline: .now() + 10) { [weak self] in self?.load() } }
    }

    @objc private func askAddress() {
        guard presentedViewController == nil else { return }
        let a = UIAlertController(title: "Adres van je Homey", message: "Bijvoorbeeld 192.168.178.20 (het dashboard gebruikt poort 8765).", preferredStyle: .alert)
        a.addTextField { [weak self] t in t.text = self?.address.isEmpty == false ? self?.address : "192.168.178."; t.keyboardType = .numbersAndPunctuation }
        a.addAction(UIAlertAction(title: "Opslaan", style: .default) { [weak self] _ in
            if let t = a.textFields?.first?.text, !t.isEmpty { self?.address = t; self?.load() }
        })
        if !address.isEmpty { a.addAction(UIAlertAction(title: "Annuleren", style: .cancel)) }
        present(a, animated: true)
    }

    // MARK: afstandsbediening → pagina

    @discardableResult
    private func js(_ code: String) -> String? {
        guard let w = web else { return nil }
        let r = w.perform(NSSelectorFromString("stringByEvaluatingJavaScriptFromString:"), with: code)
        return r?.takeUnretainedValue() as? String
    }

    private func send(_ k: String) -> String? {
        return js("(window.tvKey?window.tvKey('\(k)'):'none')")
    }

    @objc private func swiped(_ g: UISwipeGestureRecognizer) {
        switch g.direction {
        case .left: _ = send("l")
        case .right: _ = send("r")
        case .up: _ = send("u")
        case .down: _ = send("d")
        default: break
        }
    }

    override func pressesBegan(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        var handled = false
        for p in presses {
            switch p.type {
            case .leftArrow: _ = send("l"); handled = true
            case .rightArrow: _ = send("r"); handled = true
            case .upArrow: _ = send("u"); handled = true
            case .downArrow: _ = send("d"); handled = true
            case .select: _ = send("ok"); handled = true
            case .menu:
                // eerst een open (vergrote) kaart sluiten; is er niets open, dan gewoon terug naar het beginscherm
                menuConsumed = presentedViewController == nil && send("back") == "ok"
                if menuConsumed { handled = true }
            default: break
            }
        }
        if !handled { super.pressesBegan(presses, with: event) }
    }

    override func pressesEnded(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        if presses.contains(where: { $0.type == .menu }) && menuConsumed { menuConsumed = false; return }
        super.pressesEnded(presses, with: event)
    }
}

private extension String {
    func contains(_ s: Character, after offset: Int) -> Bool {
        guard count > offset else { return false }
        return self[index(startIndex, offsetBy: offset)...].contains(s)
    }
}
