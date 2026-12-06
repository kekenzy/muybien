// サイトの公開範囲
//
// LAB_ONLY: true の間は、Lab（/lab）・プライバシーポリシー（/privacy）・ピクスコの LP（/picsco）だけを出し、
//   ほかの URL は /lab（未ログインなら /lab/login）へ移す。2026-11-24〜2026-12-06 は true だった。
//
// WORK_INTAKE: 仕事の受付（サービス・料金 /services、お問い合わせ /contact、顧客ポータル /portal）を出すか。
//   2026-12-06 から、MuyBien は仕事を受け付けない永井 謙史の個人のホームページにした（Stella Studio とは分けた）。
//   false の間は上の3つをルートから外し、開かれたらトップへ移す。画面のファイルは消していない。
export const LAB_ONLY = false
export const WORK_INTAKE = false
