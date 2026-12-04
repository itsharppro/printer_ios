//
//  IT#Pro Print – © ITSharpPRO (IT Pro Software Development), Andrii Voznesenskyi. All rights reserved.
//

import UIKit

/// Printing through AirPrint (UIPrintInteractionController): either the system print dialog
/// or straight to a chosen printer (UIPrinter with an ipp:// URL – no dialog).
enum PrintService {
    struct Options {
        var jobName = "IT#Pro Print"
        var grayscale = false
        var duplex = false
        var landscape = false
        var photo = false
    }

    /// Items: URLs (PDF, images, text) or UIImages.
    static func print(items: [Any], to printerURL: URL?, options: Options, completion: @escaping (Bool, Error?) -> Void) {
        let controller = UIPrintInteractionController.shared
        let info = UIPrintInfo(dictionary: nil)
        info.jobName = options.jobName
        info.outputType = options.grayscale ? (options.photo ? .photoGrayscale : .grayscale) : (options.photo ? .photo : .general)
        info.duplex = options.duplex ? (options.landscape ? .shortEdge : .longEdge) : .none
        info.orientation = options.landscape ? .landscape : .portrait
        controller.printInfo = info
        controller.printingItem = nil
        controller.printingItems = nil
        if items.count == 1 {
            controller.printingItem = items[0]
        } else {
            controller.printingItems = items
        }

        let done: UIPrintInteractionController.CompletionHandler = { _, completed, error in
            completion(completed, error)
        }
        if let printerURL {
            controller.print(to: UIPrinter(url: printerURL), completionHandler: done)
        } else {
            controller.present(animated: true, completionHandler: done)
        }
    }

    static func canPrint(_ url: URL) -> Bool {
        UIPrintInteractionController.canPrint(url)
    }

    /// System AirPrint printer picker; returns the chosen printer URL.
    static func pickPrinter(completion: @escaping (URL?, String?) -> Void) {
        let picker = UIPrinterPickerController(initiallySelectedPrinter: nil)
        picker.present(animated: true) { controller, selected, _ in
            guard selected, let printer = controller.selectedPrinter else { return completion(nil, nil) }
            completion(printer.url, printer.displayName)
        }
    }
}
