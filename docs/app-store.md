# App Store 提出の準備

> 名前・説明・キーワードなどの正本は `docs/app-store.json`（`.github/workflows/asc.yml` の metadata が App Store Connect に API で入れる）。ここは審査の危険と、本人がすることの記録。

| 項目 | 内容 |
|---|---|
| Bundle ID | com.enludus.daily.031 |
| アプリ名 | ひと針ロジック：数字で縫う刺繍 / Stitch Logic: Cross-Stitch |
| サポート URL | https://github.com/enludus-daily/app-20261208-cross-stitch/issues |
| プライバシーポリシー URL | https://github.com/enludus-daily/app-20261208-cross-stitch/blob/main/PRIVACY.md |
| 年齢区分の答え | すべて「なし」（暴力・ギャンブル・Web 閲覧・生成 AI・ユーザーの作るものの共有なし）。4+ の想定 |
| 輸出コンプライアンス | `ITSAppUsesNonExemptEncryption = NO`（標準の暗号だけ。ビルドの答えは asc が NO で入れる） |

## 審査の危険

- 4.3(b) の種類に当たらない理由：懐中電灯・効果音・占いなどではなく、手で用意した 61 枚の図案と解き手で保証した推理パズル。前日までのアプリ（台所の言葉当てなど）とは遊びも見た目も別
- 既存のアプリとの意味のある違い：埋めたマスが色糸のクロスステッチになり、仕上がった刺繍を枠で壁に飾る（1 か月の壁）。広告なし
- 長く使える価値（4.2）：毎日の図案（全員同じ・週 1 回は 20×20）、月ごとに埋まる壁、図案集 61 枚
- 他社の名前・商標・見た目を使っていないか：名前・説明・キーワードに他社の商品名（Picross・お絵かきロジック・イラストロジックなど）は入れていない。「ノノグラム」は一般名。図案はすべて自前
- Apple Intelligence：使わない

## 収益の道筋（本人が選ぶ）

- 買い切りの Pro ¥480（StoreKit 2、`com.enludus.daily.031.pro`）。内容と勝算の表は README の「課金」
- 理由：図案は増え続ける約束をしない（サブスクにしない）。無料で毎日と 20 枚を十分に遊べ、大きい図案・過去の日・枠を使い込むほど欲しくなる
- 審査用の画像 `docs/iap/paywall.png` は、TestFlight で商品が読めるようになってから撮る（CI では「いまは購入できません」の画面になる）

## App プライバシーの答え（下書き。申告は本人。公開 API がない）

- データの収集：**なし**（根拠：通信しない、解析・広告 SDK なし、保存は端末の UserDefaults だけ）
- トラッキング：なし
- Privacy manifest：`App/Resources/PrivacyInfo.xcprivacy`（UserDefaults: CA92.1）

## スクリーンショット

CI の artifact `screenshots`（iPhone Duo のシミュレータ）。足りない画面は本人と相談。

## 本人がすること

- [ ] App プライバシーを申告する（API がない）
- [ ] 年齢区分を答える
- [ ] TestFlight で動作を確かめる（内部テストのグループ `daily-internal` に自動で配信される）
- [ ] スクリーンショットを確かめる
- [ ] 審査に提出する
