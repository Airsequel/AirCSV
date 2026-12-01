import SwiftUI

/// The bar shown above the table while finding (Cmd+F): query field,
/// match counter, previous/next buttons, and Done. Return, Shift+Return,
/// Cmd+G, Shift+Cmd+G, and Escape are handled by the table's key
/// monitor, which knows whether the field is focused.
struct FindBar: View {
  @Binding var query: String
  var isFocused: FocusState<Bool>.Binding
  let matchCount: Int
  /// Index of the selected match, if any.
  let currentMatch: Int?
  let isSearching: Bool
  let onPrevious: () -> Void
  let onNext: () -> Void
  let onDone: () -> Void

  private var status: String {
    if query.isEmpty { return "" }
    if matchCount == 0 { return isSearching ? "" : "No matches" }
    let total = matchCount.formatted()
    guard let currentMatch else { return "\(total) matches" }
    return "\((currentMatch + 1).formatted()) of \(total)"
  }

  var body: some View {
    HStack(spacing: 8) {
      HStack(spacing: 4) {
        Image(systemName: "magnifyingglass")
          .foregroundStyle(.secondary)
        TextField("Find", text: $query)
          .textFieldStyle(.plain)
          .focused(isFocused)
        if isSearching {
          ProgressView().controlSize(.mini)
        }
        Text(status)
          .foregroundStyle(.secondary)
          .monospacedDigit()
          .lineLimit(1)
          .fixedSize()
      }
      .padding(.horizontal, 6)
      .padding(.vertical, 3)
      .background(
        RoundedRectangle(cornerRadius: 6).fill(Color(nsColor: .textBackgroundColor))
      )
      .overlay(
        RoundedRectangle(cornerRadius: 6).strokeBorder(Color(nsColor: .separatorColor))
      )
      .frame(maxWidth: 400)

      ControlGroup {
        Button(action: onPrevious) {
          Image(systemName: "chevron.left")
        }
        .help("Previous match (⇧⌘G)")
        Button(action: onNext) {
          Image(systemName: "chevron.right")
        }
        .help("Next match (⌘G)")
      }
      .fixedSize()
      .disabled(matchCount == 0)

      Spacer(minLength: 0)

      Button("Done", action: onDone)
    }
    .padding(.horizontal, 10)
    .padding(.vertical, 6)
    .background(Color(nsColor: .windowBackgroundColor))
    .overlay(alignment: .bottom) { Divider() }
  }
}
