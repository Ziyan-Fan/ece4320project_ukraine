"""Convert option1_final_report.md to a LaTeX file that compiles with pdflatex.

    python3 analysis/build_tex.py

Writes ECE4320_Final_Report_Fan_Faulkner.tex in the project folder (figures
are read from figures/). Headings "N. Title" become numbered sections,
"Table N." paragraphs before a table become its caption, images become
figures, "Figure N" / "Table N" in the text become \\ref, [n] citations
become \\cite, and the References section becomes a thebibliography list.
"""
import os
import re
import sys

import mistune

HERE = os.path.dirname(os.path.abspath(__file__))
PROJ = os.path.dirname(HERE)
SRC = os.path.join(PROJ, "option1_final_report.md")
OUT = os.path.join(PROJ, "ECE4320_Final_Report_Fan_Faulkner.tex")

PREAMBLE = r"""\documentclass[11pt]{article}
\usepackage[margin=1in]{geometry}
\usepackage[T1]{fontenc}
\usepackage[utf8]{inputenc}
\usepackage{lmodern}
\usepackage{microtype}
\usepackage{graphicx}
\usepackage{booktabs}
\usepackage{tabularx}
\usepackage{array}
\usepackage[font=small,labelfont=bf]{caption}
\usepackage{enumitem}
\usepackage[hyphens]{url}
\usepackage[hidelinks]{hyperref}
\setlist{itemsep=2pt,topsep=4pt}
\setlength{\parskip}{4pt}
\setlength{\parindent}{0pt}
\renewcommand{\arraystretch}{1.15}
\newcolumntype{Y}{>{\raggedright\arraybackslash}X}
\newcolumntype{R}{>{\raggedleft\arraybackslash}X}
"""

SUPER = str.maketrans("⁰¹²³⁴⁵⁶⁷⁸⁹⁻", "0123456789-")
UNICODE = {"×": r"$\times$", "≤": r"$\le$", "≥": r"$\ge$", "–": "--", "—": "---",
           "…": r"\ldots{}", "·": r"$\cdot$", "−": "$-$", "→": r"$\rightarrow$",
           "≈": r"$\approx$"}
SPECIAL = {"\\": r"\textbackslash{}", "&": r"\&", "%": r"\%", "$": r"\$", "#": r"\#",
           "_": r"\_", "{": r"\{", "}": r"\}", "~": r"\textasciitilde{}", "^": r"\^{}"}
NUM = re.compile(r"[−\-+]?[\d.,]+\s?%?(?: pp)?\*?|[\d.]+[–-][\d.]+ pp|\d[\d,]* \(all\)|—|–|-|n/a")


def escape(text):
    out = []
    for part in re.split(r"([⁰¹²³⁴⁵⁶⁷⁸⁹⁻]+)", text):
        if part and all(c in "⁰¹²³⁴⁵⁶⁷⁸⁹⁻" for c in part):
            out.append("$^{" + part.translate(SUPER) + "}$")
            continue
        for c in part:
            out.append(SPECIAL.get(c, UNICODE.get(c, c)))
    return "".join(out)


def quotes(text):
    """Straight quotes to LaTeX quotes (not used inside code)."""
    text = re.sub(r'(^|[\s(\[/])"', r"\1``", text)
    text = text.replace('"', "''")
    return re.sub(r"(^|[\s(\[/])'", r"\1`", text)


def refs(text):
    """Figure/Table N -> \\ref, [n] -> \\cite, in already-escaped text."""
    def fig(m):
        kind, plural, rest = m.group(1), m.group(2), m.group(3)
        key = "fig" if kind == "Figure" else "tab"
        rest = re.sub(r"\d+", lambda n: rf"\ref{{{key}:{n.group(0)}}}", rest)
        return f"{kind}{plural}~{rest}"
    text = re.sub(r"\b(Figure|Table)(s?) (\d+(?:(?:, | and |--)\d+)*)", fig, text)
    text = re.sub(r"\[(\d+)\]((?:, \[\d+\])*)",
                  lambda m: r"\cite{" + ",".join("r" + n for n in re.findall(r"\d+", m.group(0))) + "}",
                  text)
    return text


class Tex:
    def __init__(self):
        self.lines = []
        self.title = None
        self.byline = None
        self.bib = []
        self.in_refs = False
        self.pending_caption = None

    # ---------- inline ----------
    def inline(self, nodes, cite=True):
        merged = []                      # the parser splits "[1]" into pieces
        for n in nodes:
            if n["type"] == "text" and merged and merged[-1]["type"] == "text":
                merged[-1] = {"type": "text", "raw": merged[-1]["raw"] + n["raw"]}
            else:
                merged.append(n)
        out = []
        for n in merged:
            t = n["type"]
            if t == "text":
                raw = n["raw"]
                parts = re.split(r"(https?://\S+)", raw)
                for i, p in enumerate(parts):
                    if i % 2:
                        url = p.rstrip(".,;)")
                        out.append(r"\url{" + url + "}" + escape(p[len(url):]))
                    else:
                        p = quotes(escape(p))
                        out.append(refs(p) if cite else p)
            elif t == "emphasis":
                inner = self.inline(n["children"], cite)
                if re.fullmatch(r"[A-Za-z]", inner):
                    out.append(f"${inner}$")
                else:
                    out.append(r"\emph{" + inner + "}")
            elif t == "strong":
                out.append(r"\textbf{" + self.inline(n["children"], cite) + "}")
            elif t == "codespan":
                code = escape(n["raw"]).replace(r"\_", r"\_\allowbreak{}").replace("/", r"/\allowbreak{}")
                out.append(r"\texttt{" + code + "}")
            elif t == "link":
                out.append(r"\href{" + n["attrs"]["url"] + "}{" + self.inline(n["children"], cite) + "}")
            elif t in ("softbreak",):
                out.append(" ")
            elif t in ("linebreak",):
                out.append(r"\\" + "\n")
            elif t == "inline_html":
                out.append(r"\\" + "\n" if n["raw"].lower().startswith("<br") else "")
            elif t == "image":
                out.append("")
            else:
                out.append(self.inline(n.get("children", []), cite))
        return "".join(out)

    def plain(self, nodes):
        return "".join(n.get("raw", "") if n["type"] == "text" else self.plain(n.get("children", []))
                       for n in nodes)

    # ---------- blocks ----------
    def block(self, n):
        t = n["type"]
        if t == "heading":
            self.heading(n)
        elif t == "paragraph":
            self.paragraph(n)
        elif t == "list":
            self.list(n)
        elif t == "table":
            self.table(n)
        elif t == "block_code":
            self.lines.append(r"\begin{verbatim}" + "\n" + n["raw"] + r"\end{verbatim}" + "\n")
        elif t in ("blank_line", "thematic_break"):
            pass
        else:
            sys.exit(f"unsupported block {t}")

    def heading(self, n):
        level = n["attrs"]["level"]
        text = self.plain(n["children"])
        if self.in_refs:
            self.end_refs()
        if level == 1:
            self.title = self.inline(n["children"])
            return
        if text == "References":
            self.in_refs = True
            return
        m = re.match(r"(\d+(?:\.\d+)*)\.? (.*)", text)
        cmd = {2: "section", 3: "subsection", 4: "subsubsection"}[level]
        if m:
            title = escape(m.group(2))
            self.lines.append(f"\\{cmd}{{{title}}}\\label{{sec:{m.group(1)}}}\n")
        else:
            self.lines.append(f"\\{cmd}*{{{escape(text)}}}\n")

    def paragraph(self, n):
        ch = n["children"]
        if self.title is not None and self.byline is None and not self.lines:
            self.byline = self.inline(ch)
            return
        if len(ch) == 1 and ch[0]["type"] == "image":
            self.figure(ch[0])
            return
        if self.in_refs:
            text = self.plain(ch)
            m = re.match(r"\[(\d+)\]\s*", text)
            if m:
                text = re.sub(r"^\[\d+\]\s*", "", self.inline(ch, cite=False))
                self.bib.append((m.group(1), text))
                return
        if ch and ch[0]["type"] == "strong" and re.match(r"Table \d+\.", self.plain(ch[0]["children"])):
            num = re.match(r"Table (\d+)\.", self.plain(ch[0]["children"])).group(1)
            self.pending_caption = (num, self.inline(ch[1:]).strip())
            return
        self.lines.append(self.inline(ch) + "\n")

    def figure(self, img):
        alt = self.plain(img["children"])
        m = re.match(r"Figure (\d+)\.\s*(.*)", alt, re.S)
        num, cap = (m.group(1), m.group(2)) if m else ("x", alt)
        cap = refs(escape(cap))
        cap = cap.replace("(displayOutcome)", r"(\texttt{displayOutcome})")
        url = img["attrs"]["url"]
        self.lines.append(
            "\\begin{figure}[!htbp]\n\\centering\n"
            f"\\includegraphics[width=\\linewidth,height=0.62\\textheight,keepaspectratio]{{{url}}}\n"
            f"\\caption{{{cap}}}\\label{{fig:{num}}}\n\\end{{figure}}\n")

    def list(self, n):
        env = "enumerate" if n["attrs"].get("ordered") else "itemize"
        self.lines.append(f"\\begin{{{env}}}")
        for item in n["children"]:
            parts = []
            for b in item["children"]:
                if b["type"] in ("block_text", "paragraph"):
                    parts.append(self.inline(b["children"]))
                elif b["type"] == "list":
                    sub = Tex(); sub.title = ""; sub.byline = ""; sub.list(b)
                    parts.append("\n".join(sub.lines))
            self.lines.append(r"  \item " + "\n".join(parts))
        self.lines.append(f"\\end{{{env}}}\n")

    def table(self, n):
        head = [c for c in n["children"] if c["type"] == "table_head"][0]
        body = [c for c in n["children"] if c["type"] == "table_body"][0]
        hdr = [self.inline(c["children"]) for c in head["children"]]
        rows = [[c for c in r["children"]] for r in body["children"]]
        plain_rows = [[self.plain(c["children"]).strip() for c in r] for r in rows]
        ncol = len(hdr)
        hplain = [self.plain(c["children"]).strip() for c in head["children"]]
        numeric = [j > 0 and all(NUM.fullmatch(r[j]) for r in plain_rows) for j in range(ncol)]
        longest = [max(len(r[j]) for r in plain_rows) for j in range(ncol)]
        spec = []
        wide = False
        for j in range(ncol):
            if numeric[j]:
                spec.append("r")
            elif longest[j] > 28:
                spec.append("Y"); wide = True
            else:
                spec.append("l")
        # split long headers of narrow columns over two lines
        for j in range(ncol):
            if spec[j] != "Y" and len(hplain[j]) > max(12, longest[j] + 2) and " " in hplain[j]:
                words = hdr[j].split(" ")
                cut = min(range(1, len(words)),
                          key=lambda c: abs(len(" ".join(words[:c])) - len(" ".join(words[c:]))))
                align = "r" if spec[j] == "r" else "l"
                hdr[j] = (f"\\begin{{tabular}}[b]{{@{{}}{align}@{{}}}}" + " ".join(words[:cut])
                          + r"\\" + " ".join(words[cut:]) + "\\end{tabular}")
        num, cap = self.pending_caption or ("x", "")
        self.pending_caption = None
        env, open_args = ("tabularx", "{\\linewidth}") if wide else ("tabular", "")
        out = ["\\begin{table}[!htbp]\n\\centering\\small",
               f"\\caption{{{cap}}}\\label{{tab:{num}}}",
               f"\\begin{{{env}}}{open_args}{{{''.join(spec)}}}", "\\toprule",
               " & ".join(hdr) + r" \\", "\\midrule"]
        for r in rows:
            out.append(" & ".join(self.inline(c["children"]) for c in r) + r" \\")
        out += ["\\bottomrule", f"\\end{{{env}}}", "\\end{table}\n"]
        self.lines.append("\n".join(out))

    def end_refs(self):
        self.lines.append("\\begin{thebibliography}{99}")
        for num, text in self.bib:
            self.lines.append(f"\\bibitem{{r{num}}} {text}\n")
        self.lines.append("\\end{thebibliography}\n")
        self.in_refs = False

    def document(self, tokens):
        for n in tokens:
            self.block(n)
        if self.in_refs:
            self.end_refs()
        parts = [p for p in re.split(r"\\\\\n", self.byline or "") if p.strip()]
        author = parts[0] if parts else ""
        date = parts[-1] if len(parts) > 1 else ""
        course = parts[1] if len(parts) > 2 else ""
        head = (PREAMBLE + f"\\title{{{self.title}}}\n"
                f"\\author{{{author}\\\\[2pt] \\normalsize {course}}}\n\\date{{{date}}}\n\n"
                "\\begin{document}\n\\maketitle\n\n")
        return head + "\n".join(self.lines) + "\n\\end{document}\n"


def main():
    md = open(SRC, encoding="utf-8").read()
    if "{{" in md:
        sys.exit("Report still has unfilled placeholders.")
    tokens = mistune.create_markdown(renderer=None, plugins=["table"])(md)
    tex = Tex().document(tokens)
    open(OUT, "w", encoding="utf-8").write(tex)
    # basic checks: every \ref has a label, every \cite a bibitem
    labels = set(re.findall(r"\\label\{([^}]+)\}", tex))
    missing = sorted(set(re.findall(r"\\ref\{([^}]+)\}", tex)) - labels)
    items = set(re.findall(r"\\bibitem\{([^}]+)\}", tex))
    cites = {c for g in re.findall(r"\\cite\{([^}]+)\}", tex) for c in g.split(",")}
    print("wrote", OUT)
    if missing:
        print("WARNING: \\ref without label:", missing)
    if cites - items:
        print("WARNING: \\cite without bibitem:", sorted(cites - items))
    left = [c for c in set(tex) if ord(c) > 127 and c not in "áéíóúñüÁÉÓ"]
    if left:
        print("WARNING: characters pdflatex may not handle:", left)


if __name__ == "__main__":
    main()
