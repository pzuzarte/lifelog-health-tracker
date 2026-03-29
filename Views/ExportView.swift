import SwiftUI
import SwiftData
import MessageUI

// MARK: - Mail Compose Wrapper

struct MailComposeView: UIViewControllerRepresentable {
    let toRecipients: [String]
    let subject: String
    let messageBody: String
    let attachmentData: Data
    let attachmentFileName: String
    @Binding var isPresented: Bool
    var onResult: ((MFMailComposeResult) -> Void)?

    func makeUIViewController(context: Context) -> MFMailComposeViewController {
        let vc = MFMailComposeViewController()
        vc.mailComposeDelegate = context.coordinator
        vc.setToRecipients(toRecipients)
        vc.setSubject(subject)
        vc.setMessageBody(messageBody, isHTML: false)
        vc.addAttachmentData(attachmentData, mimeType: "text/csv", fileName: attachmentFileName)
        return vc
    }

    func updateUIViewController(_ uiViewController: MFMailComposeViewController, context: Context) {}
    func makeCoordinator() -> Coordinator { Coordinator(self) }

    class Coordinator: NSObject, MFMailComposeViewControllerDelegate {
        let parent: MailComposeView
        init(_ parent: MailComposeView) { self.parent = parent }

        func mailComposeController(_ controller: MFMailComposeViewController,
                                   didFinishWith result: MFMailComposeResult, error: Error?) {
            parent.isPresented = false
            parent.onResult?(result)
        }
    }
}

// MARK: - Export View

struct ExportView: View {
    let entries: [LogEntry]
    @Binding var isPresented: Bool

    @State private var emailAddress        = ""
    @State private var showingMailCompose  = false
    @State private var showingUnavailable  = false
    @State private var csvData: Data       = Data()

    private var trimmedEmail: String { emailAddress.trimmingCharacters(in: .whitespaces) }
    private var isValidEmail: Bool   { trimmedEmail.contains("@") && trimmedEmail.contains(".") }

    var body: some View {
        NavigationStack {
            Form {
                Section(header: Text("Export Summary")) {
                    HStack {
                        Image(systemName: "doc.text").foregroundStyle(.secondary)
                        Text("\(entries.count) log entries will be exported").foregroundStyle(.secondary)
                    }
                }

                Section(header: Text("Recipient Email")) {
                    TextField("recipient@example.com", text: $emailAddress)
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }

                Section {
                    Button {
                        csvData = generateCSV()
                        if MFMailComposeViewController.canSendMail() {
                            showingMailCompose = true
                        } else {
                            showingUnavailable = true
                        }
                    } label: {
                        Label("Send CSV via Email", systemImage: "envelope")
                    }
                    .disabled(!isValidEmail)
                }
            }
            .navigationTitle("Export Data")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { isPresented = false }
                }
            }
            .sheet(isPresented: $showingMailCompose) {
                MailComposeView(
                    toRecipients: [trimmedEmail],
                    subject: "Tracker Data Export",
                    messageBody: "Your tracker data export is attached.",
                    attachmentData: csvData,
                    attachmentFileName: csvFileName(),
                    isPresented: $showingMailCompose
                ) { result in
                    if result == .sent { isPresented = false }
                }
            }
            .alert("Mail Not Available", isPresented: $showingUnavailable) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("This device is not configured to send mail. Please set up a Mail account in Settings.")
            }
        }
    }

    private func csvFileName() -> String {
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"
        return "tracker_export_\(f.string(from: Date())).csv"
    }

    private func generateCSV() -> Data {
        let dateFmt = DateFormatter(); dateFmt.dateStyle = .short; dateFmt.timeStyle = .none
        let timeFmt = DateFormatter(); timeFmt.dateStyle = .none;  timeFmt.timeStyle = .short

        var rows = ["Date,Time,Field Name,Value"]
        for entry in entries.sorted(by: { $0.date < $1.date }) {
            let date  = csvEscape(dateFmt.string(from: entry.date))
            let time  = csvEscape(entry.isAllDay ? "All day" : timeFmt.string(from: entry.date))
            let name  = csvEscape(entry.fieldName)
            let value = csvEscape(displayValue(for: entry))
            rows.append("\(date),\(time),\(name),\(value)")
        }
        return rows.joined(separator: "\n").data(using: .utf8) ?? Data()
    }

    private func displayValue(for entry: LogEntry) -> String {
        switch entry.value { case "true": return "Yes"; case "false": return "No"; default: return entry.value }
    }

    private func csvEscape(_ s: String) -> String {
        "\"\(s.replacingOccurrences(of: "\"", with: "\"\""))\""
    }
}
