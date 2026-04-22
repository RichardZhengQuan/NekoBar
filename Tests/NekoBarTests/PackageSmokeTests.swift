import XCTest

final class PackageSmokeTests: XCTestCase {
    func testInstallableAppIdentityStaysStable() throws {
        let packageRoot = Self.packageRoot()
        let plistURL = packageRoot
            .appending(path: "Sources")
            .appending(path: "NekoBar")
            .appending(path: "Resources")
            .appending(path: "Info.plist")
        let plistData = try Data(contentsOf: plistURL)
        let plistObject = try PropertyListSerialization.propertyList(
            from: plistData,
            options: [],
            format: nil
        )
        let plist = try XCTUnwrap(plistObject as? [String: Any])

        XCTAssertEqual(plist["CFBundleIdentifier"] as? String, "com.nekobar.app")
        XCTAssertEqual(plist["CFBundleDisplayName"] as? String, "NekoBar")
        XCTAssertEqual(plist["CFBundleExecutable"] as? String, "NekoBar")
        XCTAssertEqual(plist["CFBundleName"] as? String, "NekoBar")
        XCTAssertEqual(plist["CFBundlePackageType"] as? String, "APPL")
        XCTAssertEqual(plist["LSUIElement"] as? Bool, true)
    }

    func testXcodeAppTargetUsesSameIdentity() throws {
        let packageRoot = Self.packageRoot()
        let projectSource = try String(
            contentsOf: packageRoot
                .appending(path: "NekoBar.xcodeproj")
                .appending(path: "project.pbxproj"),
            encoding: .utf8
        )

        XCTAssertTrue(projectSource.contains("productType = \"com.apple.product-type.application\";"))
        XCTAssertTrue(projectSource.contains("PRODUCT_BUNDLE_IDENTIFIER = com.nekobar.app;"))
        XCTAssertTrue(projectSource.contains("PRODUCT_NAME = NekoBar;"))
        XCTAssertTrue(projectSource.contains("INFOPLIST_FILE = Sources/NekoBar/Resources/Info.plist;"))
        XCTAssertTrue(projectSource.contains("SKIP_INSTALL = NO;"))
    }

    func testMenuKeepsPetSelectionLightweight() throws {
        let packageRoot = Self.packageRoot()
        let menuSource = try String(
            contentsOf: packageRoot
                .appending(path: "Sources")
                .appending(path: "NekoBar")
                .appending(path: "Controllers")
                .appending(path: "StatusMenuController.swift"),
            encoding: .utf8
        )

        XCTAssertFalse(menuSource.contains("Enable Animations"))
        XCTAssertFalse(menuSource.contains("Reduced Motion"))
        XCTAssertFalse(menuSource.contains("Auto Contrast"))
        XCTAssertTrue(menuSource.contains("Pets"))
        XCTAssertTrue(menuSource.contains("Launch at Login"))
        XCTAssertTrue(menuSource.contains("About NekoBar"))
        XCTAssertTrue(menuSource.contains("Quit NekoBar"))
    }

    func testPetListIncludesLightweightChoices() throws {
        let packageRoot = Self.packageRoot()
        let rendererSource = try String(
            contentsOf: packageRoot
                .appending(path: "Sources")
                .appending(path: "NekoBar")
                .appending(path: "Rendering")
                .appending(path: "DigitalCatRenderer.swift"),
            encoding: .utf8
        )

        for petName in [
            "Cat",
            "Dog",
            "Rabbit",
            "Fox",
            "Panda",
            "Bird",
            "Hamster",
            "Bear",
            "Otter",
            "Red Panda",
            "Duck",
            "Owl",
            "Shiba",
            "Corgi",
            "Deer"
        ] {
            XCTAssertTrue(rendererSource.contains("\"\(petName)\""))
        }
    }

    private static func packageRoot() -> URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
    }
}
