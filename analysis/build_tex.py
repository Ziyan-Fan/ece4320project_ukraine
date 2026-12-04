"""Convert option1_final_report.md to an ACL-format LaTeX paper (pdflatex + bibtex).

    python3 analysis/build_tex.py

Writes ECE4320_Final_Report_Fan_Faulkner.tex in the project folder. It needs
acl.sty and acl_natbib.bst (the official ACL style files,
https://github.com/acl-org/acl-style-files), references.bib and figures/
next to it.

The first Executive Summary paragraph becomes the abstract. Headings
"N. Title" become numbered sections, "Table N." paragraphs before a table
become its caption, notes starting with "*" right after a table go inside
it, images become figures (the maps span both columns), "Figure N" /
"Table N" in the text become \\ref, and [n] citations become \\cite with the
BibTeX keys in CITE_KEYS. The appendix comes before the references, which
end the paper.
"""
import os
import re
import sys

import mistune

# The .tex is now edited by hand (ACL polish pass, December 2026). Refuse to
# overwrite it unless --force is given.

HERE = os.path.dirname(os.path.abspath(__file__))
PROJ = os.path.dirname(HERE)
SRC = os.path.join(PROJ, "option1_final_report.md")
OUT = os.path.join(PROJ, "ECE4320_Final_Report_Fan_Faulkner.tex")
BIB = os.path.join(PROJ, "references.bib")

# numbered references of the Markdown report -> BibTeX keys in references.bib
CITE_KEYS = {"1": "rennolds2026", "2": "terajima2026", "3": "iea2026", "4": "hunder2026",
             "5": "salmeron2004", "6": "brown2006", "7": "yuan2014", "8": "harris2023",
             "9": "molzahn2026", "10": "zimmerman2011"}
WIDE_FIGURES = {"1", "2", "3", "6"}      # the maps span both columns

PREAMBLE = r"""\documentclass[11pt]{article}
% "final" is the camera-ready ACL format without line numbers
% ("review" adds line numbers and hides the authors)
\usepackage[final]{acl}
\usepackage{times}
\usepackage{latexsym}
\usepackage[T1]{fontenc}
\usepackage[utf8]{inputenc}
\usepackage{microtype}
\usepackage{inconsolata}
\usepackage{graphicx}
\usepackage{booktabs}
\usepackage{tabularx}
\usepackage{array}
\usepackage{adjustbox}
\usepackage{enumitem}
\setlist{itemsep=1pt,topsep=3pt}
\newcolumntype{Y}{>{\raggedright\arraybackslash}X}
\setlength\titlebox{5.2cm}
% keep figures and tables next to the text that discusses them: allow large
% floats at the top of a page (the default limits push the tall maps, and
% every float after them, to the end of the paper)
\renewcommand{\topfraction}{0.9}
\renewcommand{\dbltopfraction}{0.9}
\renewcommand{\bottomfraction}{0.8}
\renewcommand{\textfraction}{0.07}
\renewcommand{\floatpagefraction}{0.8}
\renewcommand{\dblfloatpagefraction}{0.8}
\setcounter{topnumber}{3}
\setcounter{dbltopnumber}{3}
\setcounter{totalnumber}{5}
% pages that hold only floats start at the top instead of centering them
\makeatletter
\setlength{\@fptop}{0pt}
\setlength{\@dblfptop}{0pt}
\makeatother
% do not stretch the space between paragraphs and list items to fill a column
\raggedbottom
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
                  lambda m: r"\cite{" + ",".join(CITE_KEYS[n] for n in re.findall(r"\d+", m.group(0))) + "}",
                  text)
    return text


class Tex:
    def __init__(self):
        self.lines = []
        self.title = None
        self.byline = None
        self.bib = []                    # reference numbers listed in the Markdown
        self.in_refs = False
        self.pending_caption = None
        self.abstract = None
        self.want_abstract = False
        self.last_table = None           # index in self.lines of a table just written
        self.appendix_at = None          # index in self.lines where the appendix starts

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
        if t not in ("paragraph", "blank_line"):
            self.last_table = None if t != "table" else self.last_table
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
            self.in_refs = False         # references come from references.bib at the end
        if level == 1:
            self.title = self.inline(n["children"])
            return
        if text == "References":
            self.in_refs = True
            return
        if text == "Executive Summary":
            self.want_abstract = True    # its first paragraph is the abstract
        if text.startswith("Appendix"):
            title = escape(text.split(":", 1)[-1].strip())
            self.appendix_at = len(self.lines)
            # ragged right: long code names in a narrow column would otherwise
            # leave wide gaps between words
            self.lines.append(f"\\appendix\n\\section{{{title}}}\\label{{sec:appendix}}\n\\begingroup\\raggedright\n")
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
            self.last_table = None
            self.figure(ch[0])
            return
        if self.in_refs:
            m = re.match(r"\[(\d+)\]\s*", self.plain(ch))
            if m:
                self.bib.append(m.group(1))
                return
        if self.want_abstract:
            self.abstract = self.inline(ch)
            self.want_abstract = False
            return
        if self.last_table is not None and self.plain(ch).startswith("*"):
            note = "{\\footnotesize " + self.inline(ch) + "\\par}\n"
            t = self.lines[self.last_table]
            end = t.rindex("\\end{table")
            self.lines[self.last_table] = t[:end] + note + t[end:]
            return
        self.last_table = None
        if ch and ch[0]["type"] == "strong" and re.match(r"Table \d+\.", self.plain(ch[0]["children"])):
            num = re.match(r"Table (\d+)\.", self.plain(ch[0]["children"])).group(1)
            self.pending_caption = (num, self.inline(ch[1:]).strip())
            return
        self.lines.append(self.inline(ch) + "\n")

    def figure(self, img):
        # the caption keeps inline code and math (plain() would drop code spans)
        m = re.match(r"Figure (\d+)\.", self.plain(img["children"]))
        num = m.group(1) if m else "x"
        cap = re.sub(r"^Figure~\\ref\{fig:\d+\}\.\s*", "", self.inline(img["children"]))
        url = img["attrs"]["url"]
        env, where, width, height = (("figure*", "[!t]", r"\textwidth", "0.6") if num in WIDE_FIGURES
                                     else ("figure", "[!htbp]", r"\columnwidth", "0.4"))
        self.lines.append(
            f"\\begin{{{env}}}{where}\n\\centering\n"
            f"\\includegraphics[width={width},height={height}\\textheight,keepaspectratio]{{{url}}}\n"
            f"\\caption{{{cap}}}\\label{{fig:{num}}}\n\\end{{{env}}}\n")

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
        # wide tables span both columns; the others shrink to the column if needed
        span = wide or ncol >= 7
        float_env = "table*" if span else "table"
        env, open_args = ("tabularx", r"{\textwidth}") if wide else ("tabular", "")
        out = [f"\\begin{{{float_env}}}{'[!t]' if span else '[!htbp]'}\n\\centering\\small",
               f"\\caption{{{cap}}}\\label{{tab:{num}}}"]
        if not wide:
            out.append("\\begin{adjustbox}{max width=%s}" % (r"\textwidth" if span else r"\columnwidth"))
        out += [f"\\begin{{{env}}}{open_args}{{{''.join(spec)}}}", "\\toprule",
                " & ".join(hdr) + r" \\", "\\midrule"]
        for r in rows:
            out.append(" & ".join(self.inline(c["children"]) for c in r) + r" \\")
        out += ["\\bottomrule", f"\\end{{{env}}}"]
        if not wide:
            out.append("\\end{adjustbox}")
        out.append(f"\\end{{{float_env}}}\n")
        self.last_table = len(self.lines)
        self.lines.append("\n".join(out))

    def document(self, tokens):
        for n in tokens:
            self.block(n)
        parts = [p.strip() for p in re.split(r"\\\\\n", self.byline or "") if p.strip()]
        names = re.sub(r"^\\textbf\{(.*)\}$", r"\1", parts[0]) if parts else ""
        names = names.replace(" and ", r" \and ")
        # "ECE 4320 · Fall 2026 · Course Project, ..." -> "ECE 4320, Fall 2026" / "Course Project, ..."
        lines = []
        for p in parts[1:]:
            seg = p.split(r" $\cdot$ ")
            lines += [", ".join(seg[:2])] + seg[2:]
        info = "".join(r" \\ \normalfont " + line for line in lines)
        head = (PREAMBLE + f"\n\\title{{{self.title}}}\n\\author{{{names}{info}}}\n\n"
                "\\begin{document}\n\\maketitle\n\n"
                f"\\begin{{abstract}}\n{self.abstract or ''}\n\\end{{abstract}}\n\n")
        # ACL order: body, references, then the appendix
        cut = self.appendix_at if self.appendix_at is not None else len(self.lines)
        return (head + "\n".join(self.lines[:cut]) + "\n\\bibliography{references}\n\n"
                + "\n".join(self.lines[cut:])
                + ("\\par\\endgroup\n" if self.appendix_at is not None else "")
                + "\n\\end{document}\n")


def main():
    if os.path.exists(OUT) and "--force" not in sys.argv:
        sys.exit(OUT + " is edited by hand; run with --force to regenerate it "
                 "from the Markdown (this discards the hand edits).")
    md = open(SRC, encoding="utf-8").read()
    if "{{" in md:
        sys.exit("Report still has unfilled placeholders.")
    tokens = mistune.create_markdown(renderer=None, plugins=["table"])(md)
    doc = Tex()
    tex = doc.document(tokens)
    # "0.67^*d*" in Markdown: write the power as math
    tex = re.sub(r"([\d.]+)\\\^\{\}\$([A-Za-z])\$", r"$\1^{\2}$", tex)
    open(OUT, "w", encoding="utf-8").write(tex)
    # basic checks: every \ref has a label, every reference is in references.bib
    labels = set(re.findall(r"\\label\{([^}]+)\}", tex))
    missing = sorted(set(re.findall(r"\\ref\{([^}]+)\}", tex)) - labels)
    keys = set(re.findall(r"@\w+\{([^,\s]+),", open(BIB, encoding="utf-8").read()))
    cites = {c for g in re.findall(r"\\cite\{([^}]+)\}", tex) for c in g.split(",")}
    listed = {CITE_KEYS[n] for n in doc.bib}
    print("wrote", OUT)
    if missing:
        print("WARNING: \\ref without label:", missing)
    if cites - keys:
        print("WARNING: \\cite not in references.bib:", sorted(cites - keys))
    if listed != keys or listed - cites:
        print("WARNING: Markdown references, references.bib and citations differ:",
              sorted(listed ^ keys), sorted(listed - cites))
    for f in ("acl.sty", "acl_natbib.bst"):
        if not os.path.isfile(os.path.join(PROJ, f)):
            print(f"WARNING: {f} is missing from the project folder")
    left = [c for c in set(tex) if ord(c) > 127 and c not in "áéíóúñüÁÉÓ"]
    if left:
        print("WARNING: characters pdflatex may not handle:", left)


if __name__ == "__main__":
    main()
