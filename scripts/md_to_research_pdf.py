"""Render the QQ visual research Markdown as a polished, CJK-safe PDF."""

from __future__ import annotations

import argparse
import html
import re
from pathlib import Path

from reportlab.lib import colors
from reportlab.lib.enums import TA_CENTER, TA_JUSTIFY, TA_LEFT
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import ParagraphStyle, getSampleStyleSheet
from reportlab.lib.units import mm
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont
from reportlab.platypus import (
    KeepTogether,
    ListFlowable,
    ListItem,
    LongTable,
    PageBreak,
    Paragraph,
    SimpleDocTemplate,
    Spacer,
    TableStyle,
)

FONT_REGULAR = Path(r"C:\Windows\Fonts\msyh.ttc")
FONT_BOLD = Path(r"C:\Windows\Fonts\msyhbd.ttc")
FONT_CODE = Path(r"C:\Windows\Fonts\consola.ttf")


def register_fonts() -> None:
    if not FONT_REGULAR.exists() or not FONT_BOLD.exists():
        raise SystemExit("Microsoft YaHei fonts are required to render this Chinese report.")
    pdfmetrics.registerFont(TTFont("ResearchSans", str(FONT_REGULAR), subfontIndex=0))
    pdfmetrics.registerFont(TTFont("ResearchSansBold", str(FONT_BOLD), subfontIndex=0))
    pdfmetrics.registerFontFamily(
        "ResearchSans",
        normal="ResearchSans",
        bold="ResearchSansBold",
        italic="ResearchSans",
        boldItalic="ResearchSansBold",
    )
    if FONT_CODE.exists():
        pdfmetrics.registerFont(TTFont("ResearchMono", str(FONT_CODE)))


def inline_markup(value: str) -> str:
    tokens: dict[str, str] = {}

    def protect(rendered: str) -> str:
        key = f"@@TOKEN{len(tokens)}@@"
        tokens[key] = rendered
        return key

    value = re.sub(
        r"\[([^\]]+)\]\((https?://[^)]+)\)",
        lambda match: protect(
            f'<link href="{html.escape(match.group(2), quote=True)}" color="#1d65c3">'
            f'{html.escape(match.group(1))}</link>'
        ),
        value,
    )
    value = re.sub(
        r"`([^`]+)`",
        lambda match: protect(
            f'<font name="ResearchMono" color="#174f8a">{html.escape(match.group(1))}</font>'
        ),
        value,
    )
    value = html.escape(value)
    value = re.sub(r"\*\*([^*]+)\*\*", r"<b>\1</b>", value)
    for key, rendered in tokens.items():
        value = value.replace(key, rendered)
    return value


def build_styles() -> dict[str, ParagraphStyle]:
    base = getSampleStyleSheet()
    return {
        "cover_title": ParagraphStyle(
            "CoverTitle", parent=base["Title"], fontName="ResearchSansBold", fontSize=27,
            leading=37, alignment=TA_CENTER, textColor=colors.HexColor("#174f8a"),
            spaceAfter=10 * mm,
        ),
        "cover_subtitle": ParagraphStyle(
            "CoverSubtitle", parent=base["Normal"], fontName="ResearchSans", fontSize=12,
            leading=20, alignment=TA_CENTER, textColor=colors.HexColor("#51667f"),
        ),
        "h1": ParagraphStyle(
            "H1", parent=base["Heading1"], fontName="ResearchSansBold", fontSize=19,
            leading=27, textColor=colors.HexColor("#174f8a"), spaceBefore=7 * mm,
            spaceAfter=4 * mm, keepWithNext=True,
        ),
        "h2": ParagraphStyle(
            "H2", parent=base["Heading2"], fontName="ResearchSansBold", fontSize=15,
            leading=22, textColor=colors.HexColor("#1e8449"), spaceBefore=6 * mm,
            spaceAfter=3 * mm, keepWithNext=True,
        ),
        "h3": ParagraphStyle(
            "H3", parent=base["Heading3"], fontName="ResearchSansBold", fontSize=12.5,
            leading=19, textColor=colors.HexColor("#2e75b6"), spaceBefore=4 * mm,
            spaceAfter=2.5 * mm, keepWithNext=True,
        ),
        "body": ParagraphStyle(
            "Body", parent=base["BodyText"], fontName="ResearchSans", fontSize=10.3,
            leading=18, alignment=TA_JUSTIFY, textColor=colors.HexColor("#26384d"),
            spaceAfter=3.4 * mm, wordWrap="CJK", allowWidows=0, allowOrphans=0,
        ),
        "quote": ParagraphStyle(
            "Quote", parent=base["BodyText"], fontName="ResearchSans", fontSize=9.8,
            leading=17, leftIndent=6 * mm, rightIndent=3 * mm, borderWidth=0,
            borderColor=colors.HexColor("#174f8a"), borderPadding=(3 * mm, 4 * mm, 3 * mm, 4 * mm),
            backColor=colors.HexColor("#eef6fe"), textColor=colors.HexColor("#40566f"),
            spaceAfter=4 * mm, wordWrap="CJK",
        ),
        "bullet": ParagraphStyle(
            "Bullet", parent=base["BodyText"], fontName="ResearchSans", fontSize=10.1,
            leading=17, leftIndent=0, textColor=colors.HexColor("#26384d"), wordWrap="CJK",
        ),
        "table": ParagraphStyle(
            "Table", parent=base["BodyText"], fontName="ResearchSans", fontSize=8.2,
            leading=12.5, textColor=colors.HexColor("#26384d"), wordWrap="CJK",
        ),
        "table_head": ParagraphStyle(
            "TableHead", parent=base["BodyText"], fontName="ResearchSansBold", fontSize=8.4,
            leading=12.5, alignment=TA_CENTER, textColor=colors.white, wordWrap="CJK",
        ),
        "code": ParagraphStyle(
            "Code", parent=base["Code"], fontName="ResearchMono", fontSize=8.2,
            leading=12, leftIndent=4 * mm, rightIndent=4 * mm, borderPadding=3 * mm,
            backColor=colors.HexColor("#eaf3fc"), textColor=colors.HexColor("#173b67"),
            spaceAfter=3 * mm,
        ),
    }


def parse_table(lines: list[str], styles: dict[str, ParagraphStyle], width: float):
    rows = []
    for line in lines:
        cells = [cell.strip() for cell in line.strip().strip("|").split("|")]
        rows.append(cells)
    if len(rows) >= 2 and all(re.fullmatch(r":?-{3,}:?", cell.replace(" ", "")) for cell in rows[1]):
        del rows[1]
    column_count = max(len(row) for row in rows)
    normalized = [row + [""] * (column_count - len(row)) for row in rows]
    rendered = []
    for row_index, row in enumerate(normalized):
        style = styles["table_head"] if row_index == 0 else styles["table"]
        rendered.append([Paragraph(inline_markup(cell), style) for cell in row])
    table = LongTable(rendered, colWidths=[width / column_count] * column_count, repeatRows=1, hAlign="LEFT")
    table.setStyle(TableStyle([
        ("BACKGROUND", (0, 0), (-1, 0), colors.HexColor("#174f8a")),
        ("VALIGN", (0, 0), (-1, -1), "TOP"),
        ("GRID", (0, 0), (-1, -1), 0.35, colors.HexColor("#9dbce0")),
        ("LEFTPADDING", (0, 0), (-1, -1), 4),
        ("RIGHTPADDING", (0, 0), (-1, -1), 4),
        ("TOPPADDING", (0, 0), (-1, -1), 4),
        ("BOTTOMPADDING", (0, 0), (-1, -1), 4),
    ]))
    for row_index in range(1, len(rendered)):
        if row_index % 2 == 0:
            table.setStyle(TableStyle([("BACKGROUND", (0, row_index), (-1, row_index), colors.HexColor("#f3f8fd"))]))
    return table


def markdown_flowables(markdown_text: str, styles: dict[str, ParagraphStyle], content_width: float):
    lines = markdown_text.splitlines()
    flowables = []
    paragraph_buffer: list[str] = []
    bullets: list[str] = []
    code_lines: list[str] = []
    in_code = False

    def flush_paragraph() -> None:
        if paragraph_buffer:
            flowables.append(Paragraph(inline_markup(" ".join(part.strip() for part in paragraph_buffer)), styles["body"]))
            paragraph_buffer.clear()

    def flush_bullets() -> None:
        if bullets:
            items = [ListItem(Paragraph(inline_markup(item), styles["bullet"]), leftIndent=4 * mm) for item in bullets]
            flowables.append(ListFlowable(items, bulletType="bullet", start="circle", leftIndent=7 * mm, bulletFontName="ResearchSans", bulletColor=colors.HexColor("#2e75d2"), spaceAfter=3 * mm))
            bullets.clear()

    index = 0
    while index < len(lines):
        line = lines[index].rstrip()
        if line.startswith("```"):
            flush_paragraph(); flush_bullets()
            if in_code:
                flowables.append(Paragraph("<br/>".join(html.escape(value) for value in code_lines), styles["code"]))
                code_lines.clear()
            in_code = not in_code
            index += 1
            continue
        if in_code:
            code_lines.append(line)
            index += 1
            continue
        if line.startswith("|") and index + 1 < len(lines) and lines[index + 1].lstrip().startswith("|"):
            flush_paragraph(); flush_bullets()
            table_lines = []
            while index < len(lines) and lines[index].lstrip().startswith("|"):
                table_lines.append(lines[index])
                index += 1
            flowables.extend([parse_table(table_lines, styles, content_width), Spacer(1, 4 * mm)])
            continue
        if not line.strip():
            flush_paragraph(); flush_bullets(); index += 1; continue
        heading = re.match(r"^(#{2,4})\s+(.+)$", line)
        if heading:
            flush_paragraph(); flush_bullets()
            level = min(len(heading.group(1)) - 1, 3)
            flowables.append(Paragraph(inline_markup(heading.group(2)), styles[f"h{level}"]))
            index += 1
            continue
        if line.startswith("> "):
            flush_paragraph(); flush_bullets()
            flowables.append(Paragraph(inline_markup(line[2:]), styles["quote"]))
            index += 1
            continue
        bullet = re.match(r"^[-*]\s+(.+)$", line)
        if bullet:
            flush_paragraph(); bullets.append(bullet.group(1)); index += 1; continue
        numbered = re.match(r"^\d+\.\s+(.+)$", line)
        if numbered:
            flush_paragraph(); bullets.append(numbered.group(1)); index += 1; continue
        flush_bullets(); paragraph_buffer.append(line); index += 1

    flush_paragraph(); flush_bullets()
    return flowables


def page_decor(canvas, doc) -> None:
    canvas.saveState()
    width, height = A4
    if doc.page > 1:
        canvas.setFont("ResearchSans", 8)
        canvas.setFillColor(colors.HexColor("#61758d"))
        canvas.drawString(20 * mm, height - 13 * mm, "QQ 2000-2010 视觉谱系与 Codex 皮肤选型")
        canvas.setStrokeColor(colors.HexColor("#c5d9ed"))
        canvas.line(20 * mm, height - 16 * mm, width - 20 * mm, height - 16 * mm)
        canvas.drawCentredString(width / 2, 10 * mm, f"第 {doc.page - 1} 页")
    canvas.restoreState()


def render(source: Path, destination: Path) -> None:
    register_fonts()
    styles = build_styles()
    text = source.read_text(encoding="utf-8")
    title_match = re.search(r"^#\s+(.+)$", text, flags=re.MULTILINE)
    title = title_match.group(1) if title_match else source.stem
    metadata_match = re.search(r"^>\s+(.+)$", text, flags=re.MULTILINE)
    metadata = metadata_match.group(1) if metadata_match else ""
    body = re.sub(r"^#\s+.+\n", "", text, count=1, flags=re.MULTILINE)
    body = re.sub(r"^>\s+.+\n", "", body, count=1, flags=re.MULTILINE)

    destination.parent.mkdir(parents=True, exist_ok=True)
    doc = SimpleDocTemplate(
        str(destination), pagesize=A4, leftMargin=20 * mm, rightMargin=20 * mm,
        topMargin=21 * mm, bottomMargin=18 * mm, title=title, author="Codex-skin 项目",
        subject="QQ 2000-2010 visual research and Codex skin selection",
    )
    story = [
        Spacer(1, 38 * mm),
        Paragraph(inline_markup(title), styles["cover_title"]),
        Paragraph("横纵分析法深度研究报告", styles["cover_subtitle"]),
        Spacer(1, 8 * mm),
        Paragraph(inline_markup(metadata), styles["cover_subtitle"]),
        Spacer(1, 50 * mm),
        KeepTogether([
            Paragraph("Codex-skin 项目", styles["cover_subtitle"]),
            Spacer(1, 3 * mm),
            Paragraph("2026-07-20", styles["cover_subtitle"]),
        ]),
        PageBreak(),
    ]
    story.extend(markdown_flowables(body, styles, A4[0] - 40 * mm))
    doc.build(story, onFirstPage=page_decor, onLaterPages=page_decor)


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("source", type=Path)
    parser.add_argument("destination", type=Path)
    args = parser.parse_args()
    render(args.source.resolve(), args.destination.resolve())
    print(f"Wrote {args.destination}")


if __name__ == "__main__":
    main()
