// サイトの公開範囲
//
// LAB_ONLY: true の間は、SPA では Lab（/lab。未ログインなら /lab/login）だけを出し、ほかの URL は /lab へ移す。
//   プライバシーポリシー（/privacy）とピクスコの LP（/picsco。nginx でも /lab/login へ移す）も出さない。
//   公開するのは、nginx が直接返す静的ページのモンスタースイーパーの3ページ（/monstersweeper/privacy/・support/・legal/）だけ。
//   2026-11-24〜2026-12-06 と、2026-12-30 から true（12-06〜12-30 はトップ・プロフィール・ポートフォリオを出していた）。
//
// WORK_INTAKE: 仕事の受付（サービス・料金 /services、お問い合わせ /contact、顧客ポータル /portal）を出すか。
//   2026-12-06 から、MuyBien は仕事を受け付けない永井 謙史の個人のホームページにした（Stella Studio とは分けた）。
//   false の間は上の3つをルートから外し、開かれたらトップへ移す。画面のファイルは消していない。
export const LAB_ONLY = true
export const WORK_INTAKE = false
