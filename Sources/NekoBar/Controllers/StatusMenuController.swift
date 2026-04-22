import AppKit

@MainActor
protocol StatusMenuControllerDelegate: AnyObject {
    func statusMenuControllerWillOpenMenu(_ controller: StatusMenuController)
    func statusMenuController(_ controller: StatusMenuController, didSelectPet pet: MenuBarPet)
    func statusMenuControllerDidRequestAbout(_ controller: StatusMenuController)
    func statusMenuController(_ controller: StatusMenuController, didSetLaunchAtLogin enabled: Bool)
    func statusMenuControllerDidRequestQuit(_ controller: StatusMenuController)
}

@MainActor
final class StatusMenuController: NSObject, NSMenuDelegate {
    let menu = NSMenu()

    private weak var delegate: StatusMenuControllerDelegate?
    private let launchAtLoginAvailable: Bool
    private var petItems: [MenuBarPet: NSMenuItem] = [:]
    private var launchAtLoginItem: NSMenuItem?

    init(delegate: StatusMenuControllerDelegate, launchAtLoginAvailable: Bool) {
        self.delegate = delegate
        self.launchAtLoginAvailable = launchAtLoginAvailable
        super.init()

        buildMenu()
    }

    func update(selectedPet: MenuBarPet, launchAtLoginEnabled: Bool) {
        for (pet, item) in petItems {
            item.state = pet == selectedPet ? .on : .off
        }

        launchAtLoginItem?.state = launchAtLoginEnabled ? .on : .off
    }

    func menuWillOpen(_ menu: NSMenu) {
        delegate?.statusMenuControllerWillOpenMenu(self)
    }

    private func buildMenu() {
        menu.title = "NekoBar"
        menu.autoenablesItems = false
        menu.delegate = self

        let petsItem = NSMenuItem(title: "Pets", action: nil, keyEquivalent: "")
        let petsMenu = NSMenu(title: "Pets")
        petsMenu.autoenablesItems = false

        for pet in MenuBarPet.allCases {
            let item = NSMenuItem(
                title: pet.title,
                action: #selector(selectPet(_:)),
                keyEquivalent: ""
            )
            item.target = self
            item.representedObject = pet.rawValue
            petItems[pet] = item
            petsMenu.addItem(item)
        }

        petsItem.submenu = petsMenu
        menu.addItem(petsItem)

        if launchAtLoginAvailable {
            let item = NSMenuItem(
                title: "Launch at Login",
                action: #selector(toggleLaunchAtLogin(_:)),
                keyEquivalent: ""
            )
            item.target = self
            launchAtLoginItem = item
            menu.addItem(item)
        }

        let aboutItem = NSMenuItem(
            title: "About NekoBar",
            action: #selector(showAbout(_:)),
            keyEquivalent: ""
        )
        aboutItem.target = self
        menu.addItem(aboutItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(
            title: "Quit NekoBar",
            action: #selector(quit(_:)),
            keyEquivalent: "q"
        )
        quitItem.target = self
        menu.addItem(quitItem)
    }

    @objc private func selectPet(_ sender: NSMenuItem) {
        guard
            let rawValue = sender.representedObject as? String,
            let pet = MenuBarPet(rawValue: rawValue)
        else {
            return
        }

        delegate?.statusMenuController(self, didSelectPet: pet)
    }

    @objc private func showAbout(_ sender: NSMenuItem) {
        delegate?.statusMenuControllerDidRequestAbout(self)
    }

    @objc private func toggleLaunchAtLogin(_ sender: NSMenuItem) {
        delegate?.statusMenuController(self, didSetLaunchAtLogin: sender.state != .on)
    }

    @objc private func quit(_ sender: NSMenuItem) {
        delegate?.statusMenuControllerDidRequestQuit(self)
    }
}
