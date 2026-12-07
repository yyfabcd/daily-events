# ChronoLog (日常) — Local-First Personal Timeline & Schedule App

![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-3.13+-0175C2?logo=dart&logoColor=white)
![SQLite](https://img.shields.io/badge/SQLite-Local--First-003B57?logo=sqlite&logoColor=white)
![Tests](https://img.shields.io/badge/Tests-14_Suites-2EA043)
![Platform](https://img.shields.io/badge/Platform-Android-3DDC84?logo=android&logoColor=white)

**「過去の行動記録」と「未来の予定」を単一の時系列（タイムライン）上でシームレスに扱う、ローカルファースト（完全オフライン動作）の個人向けスケジュール・記録管理アプリです。**

> *A local-first Android timeline application built with Flutter and SQLite that unifies past activity logs and upcoming schedules into a single chronological view, featuring transactional draft persistence and schema-validated JSON backup.*

---

## 1. 開発背景・解決したい課題（Background & Motivation）

既存のカレンダーアプリやToDoアプリの多くは「未来の予定管理」と「過去の行動ログ（日記・メモ）」が別々の画面やアプリに分断されており、以下の課題を感じていました。

* **振り返りと予定確認の分断**：「今日・直近で何をしたか」を振り返りながら「明日以降の予定」を調整する際、画面を行き来する必要がある。
* **参照情報（URL・場所）の散逸**：会議のZoomリンクや会場住所をメールやチャットから毎回探し直す手間が発生する。
* **入力中のデータ消失とプライバシー**：ネットワーク環境に依存せず即座に起動・保存でき、編集途中の内容も安全に保持されるローカル完結型のツールが欲しい。

これらを解決するため、**「1本のタイムラインへの集約」「300msデバウンスによる自動下書き永続化」「厳密なスキーマ検証付きJSONバックアップ」** を備えた本アプリを設計・開発しました。

---

## 2. 実機スクリーンショット（Screenshots）

| 統合タイムライン（過去×未来） | 詳細画面（URL自動リンク＆地図連携） | 予定・記録エディタ |
| :---: | :---: | :---: |
| <img src="docs/screenshots/1_timeline.png" width="250" alt="Timeline"/> | <img src="docs/screenshots/2_detail.png" width="250" alt="Detail"/> | <img src="docs/screenshots/3_editor.png" width="250" alt="Editor"/> |

---

## 3. 主な機能（Key Features）

* **過去×未来の統合タイムライン表示**
  * 日付・開始時刻の自然順ソートに加え、長期間のデータでも高速に描画するため **最大15日付グループ単位のセグメント分割表示（ページネーション）** と「日付ジャンプ」「全文検索」「直近3日間のサマリー」「未定（日付未設定）プール」を実装。
* **外部リンク・地図アプリ連携**
  * メモ欄内のURL（`http` / `https` / `www`）を自動認識し、閲覧時はワンタップでブラウザ起動、編集時は通常のテキスト選択が可能なデュアルモードUIを実装。場所欄からはネイティブ地図アプリの起動（未導入環境ではワンタップコピー）に対応。
* **予定の重複検知と6秒間の削除Undo**
  * 時間帯が重複する既存予定がある場合は警告を提示しつつ柔軟な保存を許容。誤削除時はゴミ箱画面を増やさず、インメモリスナップショットを用いた **6秒間のトランザクション復元（Undo）** でシンプルさと安全性を両立。
* **自動下書き保存（Draft Auto-Save）**
  * 新規作成（`new`）および既存編集（`event:<id>`）の入力停止300ms後、ならびにバックグラウンド移行時に自動でSQLiteへ退避。
* **JSONエクスポート＆プレビュー付きマージ復元**
  * 正式レコードと未確定の下書きの双方をJSON形式で書き出し・読み込み可能。同一ID競合時はローカルデータを保護する安全なマージ復元を実装。

---

## 4. アーキテクチャと技術的な工夫（Architecture & Engineering Highlights）

```mermaid
flowchart LR
    UI["UI Layer\n(Timeline / Editor / Detail / Backup)"] --> Domain["Domain Layer\n(Event / Draft / Summary)"]
    UI --> Store["EventStore / BackupStore\n(Abstract Interface)"]
    Store --> SQLite["SqliteEventStore\n(sqflite / sqflite_common_ffi)"]
    SQLite --> DB[("SQLite DB v2\nevents + drafts")]
```

### ① SQLレベルの整合性制約とトランザクション設計
* `PRAGMA user_version = 2` に基づく段階的マイグレーションを実装（ダウングレード拒否・破損ファイル保護付き）。
* ドメイン層だけでなくSQLiteテーブル定義にも `CHECK` 制約（空白タイトル禁止、日付と開始・終了時刻の前後関係検証）と複合インデックス `events_timeline(event_date, start_time, sort_order, id)` を設定。
* **下書き競合（Race Condition）の防止**：デバウンス保存を直列キューで制御し、「正式保存＋対応する下書き削除」を単一トランザクション内でコミットすることで、遅延した非同期書き込みが古い下書きを再生成するバグを防止しています。

### ② 厳密なバックアップ・パーサ検証（Defensive Parsing）
* `EventBackup.parse()` にてフォーマット識別子・バージョン・必須カラム集合の完全一致・ISO-8601日付形式・重複ID検査を実施し、不正なJSONによるDB汚染を水際で防いでいます。

### ③ 14本の単体・Widgetテストと実機隔離スモークテスト
* `sqflite_common_ffi` を活用し、モックに頼らず**実SQLiteファイルに対するマイグレーション、トランザクションロールバック、下書き隔離、ページング**の自動テスト（`daily_events/test/` 配下に計14ファイル）を整備。
* 実機検証では本番DBを汚染しないよう、専用パッケージ名（`dev.local.daily_events.storage_test`）でビルド・再起動永続化を検証する2段階スモークテストを構成しています。

> より詳細なマイグレーション仕様・トランザクション制御・実機分離テストの構成については **[docs/ARCHITECTURE_JA.md](docs/ARCHITECTURE_JA.md)** をご参照ください。

---

## 5. ディレクトリ構成（Project Structure）

```text
daily_events/
├── lib/
│   ├── domain/          # ドメインモデル・時間整合性ロジック (event.dart, draft.dart, summary.dart)
│   ├── data/            # 抽象ストア・SQLite実装・JSONバックアップ検証 (sqlite_event_store.dart, backup.dart)
│   ├── ui/              # 画面・カスタムコンポーネント (timeline.dart, editor.dart, detail.dart, note_text.dart 等)
│   └── main.dart        # エントリポイント
└── test/                # 単体テスト・Widgetテスト一式 (計14スイート)
```

---

## 6. セットアップとテスト実行（Getting Started）

### 必要環境
* Flutter SDK (Dart `^3.13.7`)
* Android SDK / 実機またはエミュレータ

### 実行コマンド

```bash
cd daily_events

# 依存パッケージの取得
flutter pub get

# 静的解析（Lintチェック）
flutter analyze

# 全単体・Widgetテストの実行（14スイート）
flutter test

# Android実機またはエミュレータでの起動
flutter run
```
