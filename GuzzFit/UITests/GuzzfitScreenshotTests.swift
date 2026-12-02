import XCTest

final class GuzzfitScreenshotTests: XCTestCase {
    @MainActor
    func testCaptureCoreTabs() {
        let app = XCUIApplication()
        app.launchArguments = ["-UITesting", "-SkipOnboarding"]
        app.launch()

        let homeShot = XCTAttachment(screenshot: app.screenshot())
        homeShot.name = "01-Home"
        homeShot.lifetime = .keepAlways
        add(homeShot)

        if app.buttons["Train"].waitForExistence(timeout: 3) {
            app.buttons["Train"].tap()
            let trainShot = XCTAttachment(screenshot: app.screenshot())
            trainShot.name = "02-Train"
            trainShot.lifetime = .keepAlways
            add(trainShot)
        }

        if app.buttons["Lab"].waitForExistence(timeout: 3) {
            app.buttons["Lab"].tap()
            let labShot = XCTAttachment(screenshot: app.screenshot())
            labShot.name = "03-Lab"
            labShot.lifetime = .keepAlways
            add(labShot)
        }
    }
}
