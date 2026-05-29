//
//  ContentView.swift
//  TestesMacAppKit
//
//  Created by Débora Cristina Silva Ferreira on 28/05/26.
//

import SwiftUI
import AppKit
import Cocoa
import ApplicationServices

struct ContentView: View {
    var body: some View {
        VStack(spacing: 20) {
            
            Button("Abrir Apps") {
                abrirApps()
            }
        }
        .padding()
    }
    
    func abrirApps() {
        quitAllApps()
        let apps = [
            URL(fileURLWithPath: "/Applications/Safari.app"),
            URL(fileURLWithPath: "/System/Applications/Calculator.app"),
            URL(fileURLWithPath: "/System/Applications/Utilities/Terminal.app")
        ]
            
        for app in apps {
            NSWorkspace.shared.open(app)
        }
        
    }
    
    func quitAppViaAccessibility(app: NSRunningApplication) {
        guard !app.isTerminated else { return }
        
        let pid = app.processIdentifier
        let axApp = AXUIElementCreateApplication(pid)
        
        // Tenta o menu File > Quit via Accessibility
        var menuBar: CFTypeRef?
        let result = AXUIElementCopyAttributeValue(axApp, kAXMenuBarAttribute as CFString, &menuBar)
        
        if result == .success, let menuBar = menuBar {
            simulateCmdQ(for: pid)
        } else {
            // Fallback: terminate normal
            app.terminate()
        }
    }
    
    func simulateCmdQ(for pid: pid_t) {
        // Cria evento de teclado Cmd+Q
        let source = CGEventSource(stateID: .hidSystemState)
        
        let keyDown = CGEvent(keyboardEventSource: source, virtualKey: 0x0C, keyDown: true) // 0x0C = Q
        keyDown?.flags = .maskCommand
        
        let keyUp = CGEvent(keyboardEventSource: source, virtualKey: 0x0C, keyDown: false)
        keyUp?.flags = .maskCommand
        
        // Envia direto pro processo alvo
        keyDown?.postToPid(pid)
        keyUp?.postToPid(pid)
    }
    
    func requestAccessibilityPermission() -> Bool {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue(): true] as CFDictionary
        return AXIsProcessTrustedWithOptions(options)
    }
    
    func quitAllApps(excludeSelf: Bool = true) {
        guard AXIsProcessTrusted() else {
            print("Accessibility não concedida!")
            requestAccessibilityPermission()
            return
        }
        
        let runningApps = NSWorkspace.shared.runningApplications
        let myPID = ProcessInfo.processInfo.processIdentifier
        
        // Apps que nunca devemos fechar
        let systemBundleIDs: Set<String> = [
            "com.apple.finder",
            "com.apple.dock",
            "com.apple.systemuiserver",
            "com.apple.WindowManager"
        ]
        
        for app in runningApps {
            // Ignora o próprio app
            if excludeSelf && app.processIdentifier == myPID { continue }
            
            // Ignora apps do sistema
            if let bundleID = app.bundleIdentifier,
               systemBundleIDs.contains(bundleID) { continue }
            
            // Ignora apps de background (sem UI)
            if app.activationPolicy == .prohibited { continue }
            
            // Tenta fechar via Cmd+Q simulado
            simulateCmdQ(for: app.processIdentifier)
        }
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
            forceQuitRemaining(excluding: myPID, systemBundleIDs: systemBundleIDs)
        }
    }
    
    func forceQuitRemaining(excluding myPID: pid_t, systemBundleIDs: Set<String>) {
        for app in NSWorkspace.shared.runningApplications {
            guard app.processIdentifier != myPID,
                  app.activationPolicy != .prohibited,
                  let bid = app.bundleIdentifier,
                  !systemBundleIDs.contains(bid),
                  !app.isTerminated else { continue }
            
            app.terminate()
        }
    }
}

#Preview {
    ContentView()
}
