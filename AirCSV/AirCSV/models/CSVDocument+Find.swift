import SwiftUI
import Synchronization

/// A cell whose content contains the find query.
struct FindMatch: Equatable {
  let row: Int
  let column: Int
  let address: CellAddress
}

/// Case-insensitive substring matcher for the find bar.
///
/// ASCII queries (the common case) are matched on raw UTF-8 bytes with
/// ASCII case folding, which is ~100× faster than Foundation's
/// case-insensitive search and keeps find-as-you-type responsive on
/// files with millions of cells. Non-ASCII queries need Unicode case
/// folding and go through Foundation.
struct FindMatcher: Sendable {
  let query: String
  /// Lowercased query bytes when the query is pure ASCII.
  private let asciiNeedle: [UInt8]?

  init?(query: String) {
    guard !query.isEmpty else { return nil }
    self.query = query
    asciiNeedle =
      query.utf8.allSatisfy { $0 < 0x80 }
      ? query.utf8.map { $0 >= 65 && $0 <= 90 ? $0 | 0x20 : $0 }
      : nil
  }

  func matches(_ content: String) -> Bool {
    guard let needle = asciiNeedle else {
      return content.range(of: query, options: .caseInsensitive) != nil
    }
    var content = content
    return content.withUTF8 { haystack in
      let count = needle.count
      guard haystack.count >= count else { return false }
      for start in 0...(haystack.count - count) {
        var offset = 0
        while offset < count {
          var byte = haystack[start + offset]
          if byte >= 65 && byte <= 90 { byte |= 0x20 }
          if byte != needle[offset] { break }
          offset += 1
        }
        if offset == count { return true }
      }
      return false
    }
  }
}

/// Lets a detached find be cancelled from any thread, including the
/// `concurrentPerform` workers that have no current task.
final class FindCancellation: Sendable {
  private let flag = Atomic<Bool>(false)
  var isCancelled: Bool { flag.load(ordering: .relaxed) }
  func cancel() { flag.store(true, ordering: .relaxed) }
}

extension CSVDocument {

  /// All cells containing the query, in reading order (row by row, left
  /// to right). Pure and self-contained so it can run off the main
  /// thread. Returns nil when cancelled.
  static func findMatches(
    of matcher: FindMatcher, rows: [CSVRow], headers: [CSVHeader],
    cancellation: FindCancellation? = nil
  ) -> [FindMatch]? {
    // Columns in display order. Cells past the last header aren't shown,
    // so they're not searched.
    let columns = headers.map { (index: $0.columnIndex, id: $0.id) }
    let chunkSize = 4096
    let chunkCount = (rows.count + chunkSize - 1) / chunkSize
    var chunks = [[FindMatch]](repeating: [], count: chunkCount)
    chunks.withUnsafeMutableBufferPointer { results in
      DispatchQueue.concurrentPerform(iterations: chunkCount) { chunk in
        if cancellation?.isCancelled == true { return }
        var found: [FindMatch] = []
        for rowIndex in (chunk * chunkSize)..<min((chunk + 1) * chunkSize, rows.count) {
          let row = rows[rowIndex]
          for column in columns
          where row.cells.indices.contains(column.index)
            && matcher.matches(row.cells[column.index].content)
          {
            found.append(
              FindMatch(
                row: rowIndex, column: column.index,
                address: CellAddress(rowID: row.id, headerID: column.id)))
          }
        }
        results[chunk] = found
      }
    }
    if cancellation?.isCancelled == true { return nil }
    return chunks.flatMap { $0 }
  }

  /// The content with every case-insensitive occurrence of the query
  /// highlighted, for rendering find matches.
  static func highlighted(_ content: String, query: String) -> AttributedString {
    var attributed = AttributedString(content)
    var searchStart = attributed.startIndex
    while searchStart < attributed.endIndex,
      let range = attributed[searchStart...].range(of: query, options: .caseInsensitive)
    {
      attributed[range].backgroundColor = Color.yellow
      attributed[range].foregroundColor = Color.black
      searchStart = range.upperBound
    }
    return attributed
  }
}
