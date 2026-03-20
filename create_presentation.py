from pptx import Presentation
from pptx.util import Inches, Pt, Emu
from pptx.dml.color import RGBColor
from pptx.enum.text import PP_ALIGN
from pptx.util import Inches, Pt
import pptx.util as util

def add_slide(prs, layout_idx=6):
    slide_layout = prs.slide_layouts[layout_idx]
    return prs.slides.add_slide(slide_layout)

def set_bg(slide, r, g, b):
    background = slide.background
    fill = background.fill
    fill.solid()
    fill.fore_color.rgb = RGBColor(r, g, b)

def add_textbox(slide, text, left, top, width, height, font_size=24, bold=False,
                color=(255,255,255), align=PP_ALIGN.LEFT, italic=False):
    txBox = slide.shapes.add_textbox(Inches(left), Inches(top), Inches(width), Inches(height))
    tf = txBox.text_frame
    tf.word_wrap = True
    p = tf.paragraphs[0]
    p.alignment = align
    run = p.add_run()
    run.text = text
    run.font.size = Pt(font_size)
    run.font.bold = bold
    run.font.italic = italic
    run.font.color.rgb = RGBColor(*color)
    return txBox

def add_bullet_slide(prs, title_text, bullets, bg_color=(15, 23, 42)):
    slide = add_slide(prs)
    set_bg(slide, *bg_color)

    # Accent bar
    bar = slide.shapes.add_shape(1, Inches(0), Inches(0), Inches(0.08), Inches(7.5))
    bar.fill.solid()
    bar.fill.fore_color.rgb = RGBColor(99, 102, 241)
    bar.line.fill.background()

    # Title
    add_textbox(slide, title_text, 0.3, 0.25, 9.3, 0.8,
                font_size=28, bold=True, color=(224, 231, 255), align=PP_ALIGN.LEFT)

    # Divider
    divider = slide.shapes.add_shape(1, Inches(0.3), Inches(1.1), Inches(9.1), Inches(0.04))
    divider.fill.solid()
    divider.fill.fore_color.rgb = RGBColor(99, 102, 241)
    divider.line.fill.background()

    # Bullets
    y = 1.3
    for item in bullets:
        if isinstance(item, tuple):
            icon, txt = item
        else:
            icon, txt = "▶", item

        add_textbox(slide, icon, 0.35, y, 0.4, 0.5,
                    font_size=14, color=(165, 180, 252))
        add_textbox(slide, txt, 0.75, y, 8.8, 0.55,
                    font_size=16, color=(203, 213, 225))
        y += 0.6

    return slide


def create_presentation():
    prs = Presentation()
    prs.slide_width = Inches(10)
    prs.slide_height = Inches(7.5)

    # ── Slide 1: Title ──
    slide = add_slide(prs)
    set_bg(slide, 10, 10, 35)

    # Gradient overlay (top rect)
    top_rect = slide.shapes.add_shape(1, 0, 0, Inches(10), Inches(3.5))
    top_rect.fill.solid()
    top_rect.fill.fore_color.rgb = RGBColor(20, 20, 80)
    top_rect.line.fill.background()

    # Decorative circles
    for cx, cy, size, alpha in [(8.5, 1.0, 2.0, 40), (1.0, 6.0, 1.5, 30)]:
        c = slide.shapes.add_shape(9, Inches(cx - size/2), Inches(cy - size/2),
                                    Inches(size), Inches(size))
        c.fill.solid()
        c.fill.fore_color.rgb = RGBColor(99, 102, 241)
        c.line.color.rgb = RGBColor(129, 140, 248)
        c.line.width = util.Pt(1)

    # Main title
    add_textbox(slide, "生成AI活用", 0.5, 1.8, 9, 1.2,
                font_size=52, bold=True, color=(224, 231, 255), align=PP_ALIGN.CENTER)
    add_textbox(slide, "〜業務効率化・価値創出への実践ガイド〜", 0.5, 3.0, 9, 0.7,
                font_size=20, color=(165, 180, 252), align=PP_ALIGN.CENTER, italic=True)

    # Bottom info bar
    bar = slide.shapes.add_shape(1, 0, Inches(6.5), Inches(10), Inches(1.0))
    bar.fill.solid()
    bar.fill.fore_color.rgb = RGBColor(99, 102, 241)
    bar.line.fill.background()
    add_textbox(slide, "2026年  |  生成AI推進チーム", 0, 6.55, 10, 0.5,
                font_size=14, color=(255, 255, 255), align=PP_ALIGN.CENTER)

    # ── Slide 2: Agenda ──
    add_bullet_slide(prs, "本日のアジェンダ", [
        ("①", "生成AIとは何か？― 基本概念と最新動向"),
        ("②", "主要ツール紹介 ― ChatGPT / Copilot / Gemini 他"),
        ("③", "業務活用事例 ― 文書作成・コーディング・分析"),
        ("④", "導入効果と成功事例"),
        ("⑤", "リスク管理・セキュリティポリシー"),
        ("⑥", "導入ロードマップ・次のアクション"),
    ])

    # ── Slide 3: What is GenAI ──
    add_bullet_slide(prs, "生成AIとは？", [
        ("🤖", "大規模言語モデル（LLM）をベースに、テキスト・画像・コードなどを自律的に生成するAI技術"),
        ("📈", "ChatGPT登場（2022年11月）以降、急速に普及。月間ユーザー数は2億人超"),
        ("💡", "単なる検索ではなく「考えて答える」― 文脈理解・推論・要約・翻訳が可能"),
        ("🔑", "キーワード：LLM / GPT / プロンプトエンジニアリング / RAG / エージェント"),
        ("🌐", "マルチモーダル化が進展 ― テキスト・画像・音声・動画を横断して処理"),
    ], bg_color=(12, 20, 50))

    # ── Slide 4: Tools ──
    slide = add_slide(prs)
    set_bg(slide, 15, 23, 42)
    bar = slide.shapes.add_shape(1, Inches(0), Inches(0), Inches(0.08), Inches(7.5))
    bar.fill.solid()
    bar.fill.fore_color.rgb = RGBColor(16, 185, 129)
    bar.line.fill.background()

    add_textbox(slide, "主要生成AIツール比較", 0.3, 0.25, 9.3, 0.8,
                font_size=28, bold=True, color=(167, 243, 208), align=PP_ALIGN.LEFT)
    divider = slide.shapes.add_shape(1, Inches(0.3), Inches(1.1), Inches(9.1), Inches(0.04))
    divider.fill.solid()
    divider.fill.fore_color.rgb = RGBColor(16, 185, 129)
    divider.line.fill.background()

    tools = [
        ("ChatGPT (OpenAI)", "汎用対話・文書作成・コード生成。GPT-4oで画像対応", (99, 102, 241)),
        ("GitHub Copilot", "コーディング補完特化。IDE統合でリアルタイム提案", (59, 130, 246)),
        ("Google Gemini", "Google Workspace連携。検索・文書・スプレッドシート", (234, 179, 8)),
        ("Microsoft Copilot", "Office 365統合。Word/Excel/Teams で直接利用", (14, 165, 233)),
        ("Claude (Anthropic)", "長文処理・安全性重視。200K トークンコンテキスト", (168, 85, 247)),
    ]

    y = 1.3
    for name, desc, color in tools:
        rect = slide.shapes.add_shape(1, Inches(0.35), Inches(y - 0.05),
                                       Inches(9.2), Inches(0.7))
        rect.fill.solid()
        rect.fill.fore_color.rgb = RGBColor(30, 41, 59)
        rect.line.color.rgb = RGBColor(*color)
        rect.line.width = util.Pt(1)

        add_textbox(slide, name, 0.55, y, 2.8, 0.5,
                    font_size=14, bold=True, color=color)
        add_textbox(slide, desc, 3.4, y, 6.0, 0.5,
                    font_size=13, color=(203, 213, 225))
        y += 0.82

    # ── Slide 5: Use Cases ──
    slide = add_slide(prs)
    set_bg(slide, 15, 23, 42)
    bar = slide.shapes.add_shape(1, Inches(0), Inches(0), Inches(0.08), Inches(7.5))
    bar.fill.solid()
    bar.fill.fore_color.rgb = RGBColor(245, 101, 101)
    bar.line.fill.background()

    add_textbox(slide, "業務活用ユースケース", 0.3, 0.25, 9.3, 0.8,
                font_size=28, bold=True, color=(254, 202, 202), align=PP_ALIGN.LEFT)
    divider = slide.shapes.add_shape(1, Inches(0.3), Inches(1.1), Inches(9.1), Inches(0.04))
    divider.fill.solid()
    divider.fill.fore_color.rgb = RGBColor(245, 101, 101)
    divider.line.fill.background()

    cases = [
        ("📝 文書・メール作成", "報告書・提案書・メールの草稿生成。作成時間を最大70%削減"),
        ("💻 コーディング支援", "コード補完・レビュー・デバッグ。開発速度55%向上（GitHub調査）"),
        ("📊 データ分析・可視化", "自然言語でデータ集計・グラフ生成。SQL/Python不要"),
        ("🎧 議事録・要約", "会議録音の自動文字起こし・要点まとめ・TODO抽出"),
        ("🌍 翻訳・多言語対応", "高精度翻訳＋文化的ニュアンス調整。グローバル対応を加速"),
        ("🔍 情報収集・調査", "大量ドキュメントの要約・競合分析・市場調査を短時間で実行"),
    ]

    x_positions = [0.35, 5.05]
    y_start = 1.3
    for i, (title, desc) in enumerate(cases):
        col = i % 2
        row = i // 2
        x = x_positions[col]
        y = y_start + row * 1.7

        rect = slide.shapes.add_shape(1, Inches(x), Inches(y),
                                       Inches(4.5), Inches(1.5))
        rect.fill.solid()
        rect.fill.fore_color.rgb = RGBColor(30, 41, 59)
        rect.line.color.rgb = RGBColor(245, 101, 101)
        rect.line.width = util.Pt(1)

        add_textbox(slide, title, x + 0.15, y + 0.1, 4.2, 0.45,
                    font_size=14, bold=True, color=(254, 202, 202))
        add_textbox(slide, desc, x + 0.15, y + 0.55, 4.2, 0.85,
                    font_size=12, color=(203, 213, 225))

    # ── Slide 6: ROI / Effects ──
    slide = add_slide(prs)
    set_bg(slide, 15, 23, 42)
    bar = slide.shapes.add_shape(1, Inches(0), Inches(0), Inches(0.08), Inches(7.5))
    bar.fill.solid()
    bar.fill.fore_color.rgb = RGBColor(16, 185, 129)
    bar.line.fill.background()

    add_textbox(slide, "導入効果・ROI実績", 0.3, 0.25, 9.3, 0.8,
                font_size=28, bold=True, color=(167, 243, 208))

    divider = slide.shapes.add_shape(1, Inches(0.3), Inches(1.1), Inches(9.1), Inches(0.04))
    divider.fill.solid()
    divider.fill.fore_color.rgb = RGBColor(16, 185, 129)
    divider.line.fill.background()

    metrics = [
        ("55%", "開発速度向上", "(GitHub Copilot調査)"),
        ("40%", "文書作成時間削減", "(McKinsey, 2024)"),
        ("3.5倍", "投資対効果(ROI)", "(MIT研究報告)"),
        ("68%", "従業員満足度向上", "(Microsoft調査)"),
    ]

    x = 0.4
    for val, label, source in metrics:
        rect = slide.shapes.add_shape(1, Inches(x), Inches(1.5),
                                       Inches(2.1), Inches(2.5))
        rect.fill.solid()
        rect.fill.fore_color.rgb = RGBColor(17, 24, 39)
        rect.line.color.rgb = RGBColor(16, 185, 129)
        rect.line.width = util.Pt(2)

        add_textbox(slide, val, x + 0.1, 1.6, 1.9, 0.9,
                    font_size=36, bold=True, color=(52, 211, 153), align=PP_ALIGN.CENTER)
        add_textbox(slide, label, x + 0.05, 2.5, 2.0, 0.6,
                    font_size=13, bold=True, color=(167, 243, 208), align=PP_ALIGN.CENTER)
        add_textbox(slide, source, x + 0.05, 3.1, 2.0, 0.5,
                    font_size=10, color=(100, 116, 139), align=PP_ALIGN.CENTER, italic=True)
        x += 2.35

    # Success story
    story_box = slide.shapes.add_shape(1, Inches(0.35), Inches(4.3), Inches(9.3), Inches(2.7))
    story_box.fill.solid()
    story_box.fill.fore_color.rgb = RGBColor(17, 24, 39)
    story_box.line.color.rgb = RGBColor(16, 185, 129)
    story_box.line.width = util.Pt(1)

    add_textbox(slide, "■ 導入事例ハイライト", 0.55, 4.4, 9.0, 0.45,
                font_size=14, bold=True, color=(167, 243, 208))
    stories = [
        "・ 大手製造業A社：設計書レビューにCopilot導入 → バグ検出率30%向上・レビュー時間半減",
        "・ 金融機関B社：契約書チェックにLLM活用 → 1件あたり2時間 → 15分に短縮",
        "・ 小売業C社：カスタマーサポートにAIチャット導入 → 問合せ対応コスト45%削減",
    ]
    y = 4.85
    for s in stories:
        add_textbox(slide, s, 0.55, y, 9.0, 0.5, font_size=12, color=(203, 213, 225))
        y += 0.52

    # ── Slide 7: Risks ──
    add_bullet_slide(prs, "リスク管理・セキュリティポリシー", [
        ("🔒", "情報漏洩リスク：社外AIサービスへの機密情報・個人情報の入力を禁止。社内環境のプライベートLLMを推奨"),
        ("⚖️", "著作権・ライセンス：AI生成コンテンツの著作権帰属を確認。商業利用時はライセンス条件を精査"),
        ("🎭", "ハルシネーション：生成内容は必ず人間がファクトチェック。重要判断への盲目的な依存を避ける"),
        ("📋", "利用ガイドライン：AI利用ポリシーを策定・周知。用途・ツール・承認フローを明文化"),
        ("🔄", "継続的モニタリング：AI出力品質・コスト・セキュリティインシデントを定期的にレビュー"),
    ], bg_color=(25, 10, 15))

    # ── Slide 8: Roadmap ──
    slide = add_slide(prs)
    set_bg(slide, 15, 23, 42)
    bar = slide.shapes.add_shape(1, Inches(0), Inches(0), Inches(0.08), Inches(7.5))
    bar.fill.solid()
    bar.fill.fore_color.rgb = RGBColor(139, 92, 246)
    bar.line.fill.background()

    add_textbox(slide, "導入ロードマップ", 0.3, 0.25, 9.3, 0.8,
                font_size=28, bold=True, color=(221, 214, 254))
    divider = slide.shapes.add_shape(1, Inches(0.3), Inches(1.1), Inches(9.1), Inches(0.04))
    divider.fill.solid()
    divider.fill.fore_color.rgb = RGBColor(139, 92, 246)
    divider.line.fill.background()

    phases = [
        ("Phase 1\n1〜3ヶ月", "環境整備・パイロット", [
            "利用ポリシー策定", "ツール選定・契約", "パイロット部門選定", "初期トレーニング実施"
        ], (99, 102, 241)),
        ("Phase 2\n4〜6ヶ月", "展開・定着化", [
            "全社展開開始", "ユースケース横展開", "効果測定・改善", "社内ナレッジ共有"
        ], (16, 185, 129)),
        ("Phase 3\n7〜12ヶ月", "高度化・内製化", [
            "カスタムAI開発", "RAG・エージェント構築", "プロセス自動化", "継続的最適化"
        ], (245, 101, 101)),
    ]

    x = 0.35
    for phase, title, items, color in phases:
        rect = slide.shapes.add_shape(1, Inches(x), Inches(1.4),
                                       Inches(2.9), Inches(5.6))
        rect.fill.solid()
        rect.fill.fore_color.rgb = RGBColor(17, 24, 39)
        rect.line.color.rgb = RGBColor(*color)
        rect.line.width = util.Pt(2)

        add_textbox(slide, phase, x + 0.1, 1.5, 2.7, 0.8,
                    font_size=14, bold=True, color=color, align=PP_ALIGN.CENTER)
        add_textbox(slide, title, x + 0.1, 2.3, 2.7, 0.55,
                    font_size=13, bold=True, color=(226, 232, 240), align=PP_ALIGN.CENTER)

        y_item = 3.0
        for item in items:
            add_textbox(slide, f"• {item}", x + 0.15, y_item, 2.6, 0.5,
                        font_size=12, color=(148, 163, 184))
            y_item += 0.55

        x += 3.2

    # ── Slide 9: Next Actions ──
    add_bullet_slide(prs, "次のアクション（Next Steps）", [
        ("✅", "【今週中】 本資料を関係者に共有・生成AI活用検討会議をスケジュール"),
        ("✅", "【来月末】 利用ガイドライン・セキュリティポリシーの策定・承認"),
        ("✅", "【来月末】 パイロット部門・ユースケース決定、ツール選定・トライアル開始"),
        ("✅", "【3ヶ月後】 パイロット結果の効果測定・全社展開計画の策定"),
        ("✅", "【継続】 社内生成AIコミュニティ立ち上げ・ナレッジ共有の仕組み構築"),
    ], bg_color=(12, 20, 50))

    # ── Slide 10: Closing ──
    slide = add_slide(prs)
    set_bg(slide, 10, 10, 35)

    for cx, cy, size, color in [(8.0, 1.5, 2.5, (99, 102, 241)), (2.0, 6.0, 2.0, (139, 92, 246))]:
        c = slide.shapes.add_shape(9, Inches(cx - size/2), Inches(cy - size/2),
                                    Inches(size), Inches(size))
        c.fill.solid()
        c.fill.fore_color.rgb = RGBColor(*color)
        c.line.fill.background()

    add_textbox(slide, "生成AIで、仕事を変えよう", 0.5, 2.0, 9, 1.0,
                font_size=38, bold=True, color=(224, 231, 255), align=PP_ALIGN.CENTER)
    add_textbox(slide, "The Future of Work is AI-Augmented", 0.5, 3.1, 9, 0.6,
                font_size=18, color=(165, 180, 252), align=PP_ALIGN.CENTER, italic=True)
    add_textbox(slide, "ご質問・お問い合わせは生成AI推進チームまで", 0.5, 4.0, 9, 0.5,
                font_size=15, color=(148, 163, 184), align=PP_ALIGN.CENTER)

    bar = slide.shapes.add_shape(1, 0, Inches(6.5), Inches(10), Inches(1.0))
    bar.fill.solid()
    bar.fill.fore_color.rgb = RGBColor(99, 102, 241)
    bar.line.fill.background()
    add_textbox(slide, "2026年  |  生成AI推進チーム  |  Thank you!", 0, 6.55, 10, 0.5,
                font_size=14, color=(255, 255, 255), align=PP_ALIGN.CENTER)

    prs.save("生成AI活用資料.pptx")
    print("✓ 生成AI活用資料.pptx を作成しました")
    print(f"  スライド数: {len(prs.slides)}")

if __name__ == "__main__":
    create_presentation()
