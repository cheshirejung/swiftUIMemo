//
//  ContentView.swift
//  SwiftUIMemo
//
//  Created by Yookyung Jung on 3/6/26.
//

import SwiftUI

// MARK: - Model

struct Memo: Identifiable, Codable {
    var id = UUID()
    var title: String
    var content: String
    var date: Date
    var isPinned: Bool = false

    var preview: String {
        content.isEmpty ? "내용 없음" : String(content.prefix(80))
    }
}

// MARK: - ViewModel

class MemoViewModel: ObservableObject {
    @Published var memos: [Memo] = [] {
        didSet { save() }
    }
    @Published var searchText: String = ""

    private let saveKey = "memos_data"

    init() { load() }

    var filteredMemos: [Memo] {
        let sorted = memos.sorted {
            if $0.isPinned != $1.isPinned { return $0.isPinned }
            return $0.date > $1.date
        }
        if searchText.isEmpty { return sorted }
        return sorted.filter {
            $0.title.localizedCaseInsensitiveContains(searchText) ||
            $0.content.localizedCaseInsensitiveContains(searchText)
        }
    }

    func addMemo() -> Memo {
        let memo = Memo(title: "", content: "", date: Date())
        memos.insert(memo, at: 0)
        return memo
    }

    func update(_ memo: Memo) {
        if let idx = memos.firstIndex(where: { $0.id == memo.id }) {
            memos[idx] = memo
        }
    }

    func delete(at offsets: IndexSet) {
        let ids = offsets.map { filteredMemos[$0].id }
        memos.removeAll { ids.contains($0.id) }
    }

    func togglePin(_ memo: Memo) {
        if let idx = memos.firstIndex(where: { $0.id == memo.id }) {
            memos[idx].isPinned.toggle()
        }
    }

    private func save() {
        if let data = try? JSONEncoder().encode(memos) {
            UserDefaults.standard.set(data, forKey: saveKey)
        }
    }

    private func load() {
        if let data = UserDefaults.standard.data(forKey: saveKey),
           let decoded = try? JSONDecoder().decode([Memo].self, from: data) {
            memos = decoded
        }
    }
}

// MARK: - Main List View

struct ContentView: View {
    @StateObject private var vm = MemoViewModel()
    @State private var selectedMemo: Memo?
    @State private var isEditing = false

    var body: some View {
        NavigationStack {
            Group {
                if vm.filteredMemos.isEmpty {
                    emptyState
                } else {
                    memoList
                }
            }
            .navigationTitle("메모")
            .searchable(text: $vm.searchText, prompt: "검색")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        let newMemo = vm.addMemo()
                        selectedMemo = newMemo
                        isEditing = true
                    } label: {
                        Image(systemName: "square.and.pencil")
                            .font(.title2)
                    }
                }
            }
            .sheet(isPresented: $isEditing) {
                if let memo = selectedMemo {
                    EditMemoView(memo: memo, vm: vm)
                }
            }
        }
    }

    // MARK: Empty State
    var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "note.text")
                .font(.system(size: 60))
                .foregroundColor(.secondary)
            Text(vm.searchText.isEmpty ? "메모가 없습니다" : "검색 결과 없음")
                .font(.title2).bold()
            Text(vm.searchText.isEmpty ? "우측 상단 버튼을 눌러 메모를 추가하세요." : "'\(vm.searchText)'에 대한 메모를 찾을 수 없습니다.")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding()
    }

    // MARK: Memo List
    var memoList: some View {
        List {
            ForEach(vm.filteredMemos) { memo in
                MemoRowView(memo: memo)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        selectedMemo = memo
                        isEditing = true
                    }
                    .swipeActions(edge: .leading) {
                        Button {
                            vm.togglePin(memo)
                        } label: {
                            Label(memo.isPinned ? "고정 해제" : "고정",
                                  systemImage: memo.isPinned ? "pin.slash" : "pin")
                        }
                        .tint(.orange)
                    }
                    .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                        Button(role: .destructive) {
                            vm.memos.removeAll { $0.id == memo.id }
                        } label: {
                            Label("삭제", systemImage: "trash")
                        }
                    }
            }
        }
        .listStyle(.insetGrouped)
    }
}

// MARK: - Memo Row

struct MemoRowView: View {
    let memo: Memo

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    if memo.isPinned {
                        Image(systemName: "pin.fill")
                            .font(.caption)
                            .foregroundColor(.orange)
                    }
                    Text(memo.title.isEmpty ? "제목 없음" : memo.title)
                        .font(.headline)
                        .foregroundColor(memo.title.isEmpty ? .secondary : .primary)
                        .lineLimit(1)
                }
                Text(memo.preview)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .lineLimit(2)
                Text(memo.date.formatted(date: .abbreviated, time: .shortened))
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
            Spacer()
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Edit View

struct EditMemoView: View {
    @Environment(\.dismiss) var dismiss
    @State var memo: Memo
    let vm: MemoViewModel

    @FocusState private var focusField: Field?
    enum Field { case title, content }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 0) {
                TextField("제목", text: $memo.title)
                    .font(.title2.bold())
                    .padding(.horizontal)
                    .padding(.top, 12)
                    .focused($focusField, equals: .title)
                    .submitLabel(.next)
                    .onSubmit { focusField = .content }

                Divider().padding(.vertical, 8)

                TextEditor(text: $memo.content)
                    .font(.body)
                    .padding(.horizontal, 10)
                    .focused($focusField, equals: .content)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("취소") {
                        // 새 메모이고 내용이 없으면 삭제
                        if memo.title.isEmpty && memo.content.isEmpty {
                            vm.memos.removeAll { $0.id == memo.id }
                        }
                        dismiss()
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("저장") { saveMemo() }
                        .bold()
                        .disabled(memo.title.isEmpty && memo.content.isEmpty)
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("완료") { focusField = nil }
                }
            }
            .onAppear {
                // 새 메모이면 제목 필드에 포커스
                if memo.title.isEmpty { focusField = .title }
            }
        }
    }

    func saveMemo() {
        memo.date = Date()
        vm.update(memo)
        dismiss()
    }
}
