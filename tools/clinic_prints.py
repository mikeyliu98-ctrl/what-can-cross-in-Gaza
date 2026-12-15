"""Generate bilingual noticeboards and Rania's postcards for the hospital.

Run with Python 3 and Inkscape 1.2+ on Linux. All graphics are original
illustrations. Use the same embedded Arabic and English faces as the game.
"""

import os
import subprocess
import tempfile
from pathlib import Path
from xml.sax.saxutils import escape

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "textures/hospital/clinic_prints.png"
PAPER = "#fff6df"
INK = "#243d43"


def label(text, y, size, fill=INK, arabic=False, x=128):
    family = "Noto Sans Arabic" if arabic else "Barlow"
    weight = 400 if arabic else 700
    return f'<text x="{x}" y="{y}" text-anchor="middle" fill="{fill}" font-family="{family}" font-size="{size}" font-weight="{weight}">{escape(text)}</text>'


notices = [
    (
        "مكتب الاستقبال",
        "RECEPTION",
        "نحن هنا لمساعدتكم",
        "Ask us for directions",
        "#25655c",
        '<circle r="49"/><path d="M-50 47 L-32 19 L-13 37Z"/><circle cy="-24" r="6" fill="currentColor"/><path d="M-4 -9h9v39h-9z" fill="currentColor"/>',
    ),
    (
        "الحديقة",
        "COURTYARD",
        "تفضلوا بالجلوس",
        "Seating in the shade",
        "#477460",
        '<path d="M0 49v-85 M0 12L-29 -11 M0 -5L26 -28" stroke-width="5" stroke="#f9edcc"/><path d="M-8 12Q-59 13 -55 -31Q-8 -33 -8 12 M8 -3Q8 -49 55 -48Q53 -3 8 -3 M8 29Q11 -4 48 -2Q50 29 8 29"/>',
    ),
    (
        "نظافة اليدين",
        "HAND HYGIENE",
        "الماء والصابون",
        "Use soap and water",
        "#357798",
        '<path d="M0 -55 Q-65 20 0 29Q65 20 0 -55Z"/><circle cx="-42" cy="0" r="8"/><circle cx="34" cy="-19" r="13"/><path d="M-55 54v-10l23 -14h42v8h-27v4h25l31 -17q27 -4 5 10l-31 19z"/>',
    ),
    (
        "الصيدلية",
        "PHARMACY",
        "يرجى انتظار الدور",
        "Please wait your turn",
        "#a45341",
        '<rect x="-58" y="-19" height="38" width="116" rx="19" transform="rotate(-37)"/><circle cx="31" cy="27" r="21"/><path d="M-15 -19L15 19 M18 14L44 40" stroke-width="5" stroke="currentColor"/>',
    ),
    (
        "قاعة الانتظار",
        "WAITING ROOM",
        "شكراً لصبركم",
        "Thank you for waiting",
        "#356e7c",
        '<circle r="47"/><circle r="39" fill="currentColor"/><path d="M0 -32V2L18 17" stroke="white" fill="none" stroke-width="5"/>',
    ),
    (
        "من فضلكم",
        "QUIET PLEASE",
        "يرجى التزام الهدوء",
        "Silence your phone",
        "#875341",
        '<rect x="-28" y="-46" width="56" height="92" rx="9"/><rect x="-23" y="-37" width="46" height="68" fill="currentColor"/><circle cy="39" r="3" fill="currentColor"/><path d="M-49 -47L49 47" stroke="currentColor" stroke-width="16"/><path d="M-49 -47L49 47" stroke="white" stroke-width="7"/>',
    ),
    (
        "المواعيد",
        "APPOINTMENTS",
        "استفسر عند الاستقبال",
        "Ask at reception",
        "#26716d",
        '<rect x="-47" y="-44" width="94" height="88" rx="7"/><path d="M-47 -23h94M-26 -34v-17 M26 -34v-17 M-24 5L-6 22L27 -9" fill="none" stroke-width="7" stroke="currentColor"/>',
    ),
    (
        "القراءة",
        "BOOK CORNER",
        "اختر كتاباً",
        "Choose a book",
        "#b87536",
        '<path d="M-55 -37Q-30 -44 -3 -28V43Q-30 27 -55 33Z M55 -37Q30 -44 3 -28V43Q30 27 55 33Z"/>',
    ),
]


def poster(i, data):
    name, title, ar, en, col, icon = data
    pieces = [
        f'<g transform="translate({i % 4 * 256} {i // 4 * 352})">',
        f'<rect width="256" height="352" fill="{col}"/>',
        f'<rect x="10" y="12" width="236" height="328" fill="{PAPER}"/>',
        label(name, 57, 23, col, True),
        label(title, 88, 21, col),
        f'<circle cx="128" cy="175" r="70" fill="{col}"/>',
        f'<g transform="translate(128 175)" color="{col}" fill="{PAPER}">{icon}</g>',
        label(ar, 287, 19, INK, True),
        label(en, 316, 16),
        "</g>",
    ]
    return "".join(pieces)


def clock():
    pieces = ['<g transform="translate(160 864)"><circle r="159" fill="#fcf5dd"/>']
    for i in range(60):
        length = 16 if i % 5 == 0 else 8
        pieces.append(
            f'<path d="M0 -146v{length}" stroke-width="{length / 3}" stroke="{INK}" transform="rotate({i * 6})"/>'
        )
        if i % 5 == 0:
            pieces.append(
                f'<g transform="rotate({i * 6}) translate(0 -105) rotate({-i * 6})">{label(str(i // 5 or 12), 10, 34, x=0)}</g>'
            )
    return "".join(pieces) + "</g>"


def cards():
    # A sailboat in the harbour and citrus from the courtyard.
    parts = [
        """<g transform="translate(320 704)">
    <rect width="352" height="254" fill="#edd3a9"/>
    <circle cx="239" cy="107" r="64" fill="#c95835"/>
    <path d="M0 147Q45 125 86 136L193 170H352V254H0" fill="#215667"/>
    <path d="M0 161Q210 175 352 139V254H0" fill="#28858b"/>
    <path d="M0 200Q175 140 352 219V254H0" fill="#09536b"/>
    <path d="M0 224Q174 248 352 209V254H0" fill="#2c7779"/>
    <path d="M80 179H203L185 193H97Z" fill="#282d36"/>
    <path d="M121 167L155 43L190 167Z M111 167H85L149 47Z" fill="#fff3cd"/>
    <path d="M52 51l14 6 19 -9 M91 93l15 5 16 -9" stroke="#155164" stroke-width="3" fill="none"/>
    </g><clipPath id="frame"><rect width="352" height="254"/></clipPath>
    <g transform="translate(672 704)" clip-path="url(#frame)"><rect width="352" height="254" fill="#98c3b4"/>"""
    ]
    for x, y, a in [(21, 24, 16), (183, 138, 88), (251, 74, 194), (79, 160, 1), (181, -20, 9), (313, 221, 113)]:
        parts.append(f"""<g transform="translate({x} {y}) rotate({a})">
        <circle r="59" fill="#be501e"/><circle cx="-8" cy="-6" r="51" fill="#f79531"/>
        <circle cx="-28" cy="-18" r="11" fill="#ffe184"/>
        <path d="M-2 -56Q41 -120 93 -76Q66 -38 -2 -56Z" fill="#155549"/>
        <path d="M-8 -54Q-45 -16 -116 -67Q-51 -111 -8 -54Z" fill="#427b58"/>
        <path d="M75 -76L-5 -54H-79" stroke="#afaa47" stroke-width="3" fill="none"/>
        </g>""")
    return "".join(parts) + "</g>"


def main():
    svg = [
        '<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024">',
        '<rect width="1024" height="1024" fill="#fcf5dd"/>',
    ]
    svg.extend(poster(i, d) for i, d in enumerate(notices))
    svg.extend((clock(), cards(), "</svg>"))
    with tempfile.TemporaryDirectory() as work:
        cfg = Path(work) / "fonts.conf"
        cfg.write_text(
            f"<fontconfig><dir>{escape(str(ROOT / 'fonts'))}</dir><cachedir>{escape(work)}</cachedir><include>/etc/fonts/fonts.conf</include></fontconfig>"
        )
        source = Path(work) / "atlas.svg"
        source.write_text("".join(svg), encoding="utf-8")
        subprocess.run(
            ["inkscape", str(source), f"--export-filename={OUT}", "--export-png-color-mode=RGB_8"],
            env=dict(os.environ, FONTCONFIG_FILE=str(cfg), HOME=work),
            check=True,
        )


if __name__ == "__main__":
    main()
