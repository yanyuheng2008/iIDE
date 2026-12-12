//
//  ISHIDERootViewController.swift
//  AOK-Workstation IDE
//
//  SceneDelegate creates this class through Objective-C runtime lookup
//  (ISHIDEMakeRootViewController in IDEHost.m), which avoids adding the Swift
//  generated header to the app delegate.
//

import SwiftUI
import UIKit

@objc(ISHIDERootViewController)
final class ISHIDERootViewController: UIHostingController<IDERootView> {
    @objc init() {
        super.init(rootView: IDERootView())
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var prefersStatusBarHidden: Bool { false }
    override var preferredStatusBarStyle: UIStatusBarStyle { .lightContent }
}
