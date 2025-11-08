//
//  PostViewController.swift
//  lab-insta-parse
//
//  Created by Charlie Hieger on 11/1/22.
//

import UIKit
import PhotosUI
import ParseSwift
import CoreLocation
import ImageIO
import UniformTypeIdentifiers

class PostViewController: UIViewController {

    // MARK: Outlets
    @IBOutlet weak var shareButton: UIBarButtonItem!
    @IBOutlet weak var captionTextField: UITextField!
    @IBOutlet weak var previewImageView: UIImageView!

    private var pickedImage: UIImage?
    private var extractedLocation: String?

    override func viewDidLoad() {
        super.viewDidLoad()
        
        let locationManager = CLLocationManager()
        locationManager.requestWhenInUseAuthorization()
    }

    @IBAction func onPickedImageTapped(_ sender: UIBarButtonItem) {
        // TODO: Pt 1 - Present Image picker
        // Create and configure PHPickerViewController

        // Create a configuration object
        var config = PHPickerConfiguration()

        // Set the filter to only show images as options (i.e. no videos, etc.).
        config.filter = .images

        // Request the original file format. Fastest method as it avoids transcoding.
        config.preferredAssetRepresentationMode = .current

        // Only allow 1 image to be selected at a time.
        config.selectionLimit = 1

        // Instantiate a picker, passing in the configuration.
        let picker = PHPickerViewController(configuration: config)

        // Set the picker delegate so we can receive whatever image the user picks.
        picker.delegate = self

        // Present the picker
        present(picker, animated: true)
    }

    @IBAction func onShareTapped(_ sender: Any) {
        // Dismiss Keyboard
        view.endEditing(true)

        // TODO: Pt 1 - Create and save Post

        // Unwrap optional pickedImage
        guard let image = pickedImage,
              // Create and compress image data (jpeg) from UIImage
              let imageData = image.jpegData(compressionQuality: 0.1) else {
            return
        }

        // Create a Parse File by providing a name and passing in the image data
        let imageFile = ParseFile(name: "image.jpg", data: imageData)

        // Create Post object
        var post = Post()

        // Set properties
        post.imageFile = imageFile
        post.caption = captionTextField.text

        // Set the user as the current user
        post.user = User.current

        post.location = extractedLocation ?? "Unknown location"

        // Save post (async)
        post.save { [weak self] result in

            // Switch to the main thread for any UI updates
            DispatchQueue.main.async {
                switch result {
                case .success(let post):
                    print("✅ Post Saved! \(post)")

                    // TODO: Pt 2 - Update user's last posted date
                    // Get the current user
                    if var currentUser = User.current {

                        // Update the `lastPostedDate` property on the user with the current date.
                        currentUser.lastPostedDate = Date()

                        // Save updates to the user (async)
                        currentUser.save { [weak self] result in
                            switch result {
                            case .success(let user):
                                print("✅ User Saved! \(user)")

                                // Switch to the main thread for any UI updates
                                DispatchQueue.main.async {
                                    // Return to previous view controller
                                    self?.navigationController?.popViewController(animated: true)
                                }

                            case .failure(let error):
                                self?.showAlert(description: error.localizedDescription)
                            }
                        }
                    }

                case .failure(let error):
                    self?.showAlert(description: error.localizedDescription)
                }
            }
        }
    }

    @IBAction func onTakePhotoTapped(_ sender: Any) {
        // TODO: Pt 2 - Present camera


    }

    @IBAction func onViewTapped(_ sender: Any) {
        // Dismiss keyboard
        view.endEditing(true)
    }
}

// TODO: Pt 1 - Add PHPickerViewController delegate and handle picked image.
// MARK: - PHPickerViewControllerDelegate
// MARK: - PHPickerViewControllerDelegate
extension PostViewController: PHPickerViewControllerDelegate {
    
    func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
        picker.dismiss(animated: true)
        
        guard let provider = results.first?.itemProvider,
              provider.hasItemConformingToTypeIdentifier(UTType.image.identifier) else { return }
        
        provider.loadFileRepresentation(forTypeIdentifier: UTType.image.identifier) { [weak self] url, error in
            guard let self = self, let url = url else { return }
            
            // Copy the picked file to a temp location we can access
            let tempUrl = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".jpg")
            try? FileManager.default.copyItem(at: url, to: tempUrl)
            
            // Try to extract EXIF GPS metadata
            if let imageSource = CGImageSourceCreateWithURL(tempUrl as CFURL, nil),
               let metadata = CGImageSourceCopyPropertiesAtIndex(imageSource, 0, nil) as? [CFString: Any],
               let gps = metadata[kCGImagePropertyGPSDictionary] as? [CFString: Any] {
                
                // Debug print if you want to inspect metadata
                // print("📸 EXIF GPS:", gps)
                
                if let latitude = gps[kCGImagePropertyGPSLatitude] as? CLLocationDegrees,
                   let latitudeRef = gps[kCGImagePropertyGPSLatitudeRef] as? String,
                   let longitude = gps[kCGImagePropertyGPSLongitude] as? CLLocationDegrees,
                   let longitudeRef = gps[kCGImagePropertyGPSLongitudeRef] as? String {
                    
                    // Correct the signs based on hemisphere references
                    var lat = latitude
                    var lon = longitude
                    
                    if latitudeRef == "S" { lat = -lat }
                    if longitudeRef == "W" { lon = -lon }
                    
                    let location = CLLocation(latitude: lat, longitude: lon)
                    let geocoder = CLGeocoder()
                    
                    geocoder.reverseGeocodeLocation(location) { placemarks, error in
                        if let placemark = placemarks?.first {
                            let locationString = [
                                placemark.locality,
                                placemark.administrativeArea
                            ].compactMap { $0 }.joined(separator: ", ")
                            
                            DispatchQueue.main.async {
                                self.extractedLocation = locationString
                                self.previewImageView.image = UIImage(contentsOfFile: tempUrl.path)
                                self.pickedImage = UIImage(contentsOfFile: tempUrl.path)
                                print("✅ Extracted location:", locationString)
                            }
                        } else {
                            DispatchQueue.main.async {
                                self.extractedLocation = "📍 Location unavailable"
                                self.previewImageView.image = UIImage(contentsOfFile: tempUrl.path)
                                self.pickedImage = UIImage(contentsOfFile: tempUrl.path)
                                print("⚠️ Reverse geocoding failed:", error?.localizedDescription ?? "Unknown error")
                            }
                        }
                    }
                } else {
                    // GPS dictionary present but missing lat/long refs
                    DispatchQueue.main.async {
                        self.extractedLocation = "📍 Location unavailable"
                        self.previewImageView.image = UIImage(contentsOfFile: tempUrl.path)
                        self.pickedImage = UIImage(contentsOfFile: tempUrl.path)
                        print("⚠️ GPS metadata found but incomplete.")
                    }
                }
            } else {
                // No GPS metadata at all
                DispatchQueue.main.async {
                    self.extractedLocation = "📍 Location unavailable"
                    self.previewImageView.image = UIImage(contentsOfFile: tempUrl.path)
                    self.pickedImage = UIImage(contentsOfFile: tempUrl.path)
                    print("❌ No GPS metadata in image.")
                }
            }
        }
    }
}


// TODO: Pt 2 - Add UIImagePickerControllerDelegate + UINavigationControllerDelegate
