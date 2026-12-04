"""Convert option1_final_report.md to PDF (needs mistune and Google Chrome).

The intermediate HTML goes to a temporary folder; it refers to the figures
by absolute path, so nothing but the PDF is written to the project folder.
"""
import os, re, subprocess, sys, tempfile
import mistune

HERE = os.path.dirname(os.path.abspath(__file__))
PROJ = os.path.dirname(HERE)
SRC = os.path.join(PROJ, "option1_final_report.md")
PDF = os.path.join(PROJ, "ECE4320_Final_Report_Fan_Faulkner.pdf")
CHROME = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"

CSS = """
@page { size: Letter; margin: 0.9in 0.85in; }
body { font-family: "Charter", "Georgia", serif; font-size: 11pt; line-height: 1.45;
       color: #191919; max-width: 7in; margin: 0 auto; }
h1 { font-family: "Helvetica Neue", Helvetica, sans-serif; font-size: 19pt; line-height: 1.2;
     margin: 0 0 6pt; }
h2 { font-family: "Helvetica Neue", Helvetica, sans-serif; font-size: 13.5pt; margin: 18pt 0 6pt;
     break-after: avoid; }
h3 { font-family: "Helvetica Neue", Helvetica, sans-serif; font-size: 11.5pt; margin: 12pt 0 4pt;
     break-after: avoid; }
p { margin: 0 0 8pt; text-align: justify; hyphens: auto; }
.byline { font-family: "Helvetica Neue", Helvetica, sans-serif; color: #444; margin-bottom: 14pt; }
table { border-collapse: collapse; margin: 6pt auto 12pt; font-size: 9.2pt; break-inside: avoid;
        font-family: "Helvetica Neue", Helvetica, sans-serif; }
th, td { border-bottom: 1px solid #d0d0d0; padding: 3pt 6pt; vertical-align: top; }
th { border-bottom: 1.5px solid #555; text-align: left; }
td.num, th.num { text-align: right; font-variant-numeric: tabular-nums; }
caption, .tcap { caption-side: top; font-size: 9.5pt; text-align: left; margin-bottom: 4pt;
        font-family: "Helvetica Neue", Helvetica, sans-serif; color: #333; }
figure { margin: 8pt 0 12pt; break-inside: avoid; text-align: center; }
figure img { max-width: 100%; }
figcaption { font-size: 9.5pt; text-align: left; color: #333; margin-top: 4pt;
             font-family: "Helvetica Neue", Helvetica, sans-serif; }
code { font-family: Menlo, monospace; font-size: 9pt; }
ul { margin: 0 0 8pt; } li { margin-bottom: 3pt; }
.refs p { text-align: left; padding-left: 2.2em; text-indent: -2.2em; font-size: 9.8pt; word-break: break-word; }
"""


def main():
    md = open(SRC, encoding="utf-8").read()
    if "{{" in md:
        sys.exit("Report still has unfilled placeholders.")
    render = mistune.create_markdown(plugins=["table"], escape=False)
    html = render(md)
    # figures: a paragraph holding only an image becomes <figure> with caption
    html = re.sub(r'<p><img src="([^"]+)" alt="([^"]*)" ?/?></p>',
                  r'<figure><img src="\1" alt="\2"><figcaption>\2</figcaption></figure>', html)
    # table captions: a paragraph starting with "Table N." just before a table
    html = re.sub(r'<p>(<strong>Table \d+\.</strong>.*?)</p>\s*<table>',
                  r'<table><caption>\1</caption>', html, flags=re.S)
    # right-align columns whose body cells are all numbers (a trailing * marks a note)
    num = re.compile(r'[−\-+]?[\d.,]+\s?%?(?: pp)?\*?|[\d.]+–[\d.]+ pp|\d[\d,]* \(all\)|—|–|-|n/a')

    def align(m):
        table = m.group(0)
        rows = re.findall(r'<tr>(.*?)</tr>', table, flags=re.S)
        body = [re.findall(r'<td[^>]*>(.*?)</td>', r, flags=re.S) for r in rows]
        body = [r for r in body if r]
        ncol = max((len(r) for r in body), default=0)
        isnum = [all(c < len(r) and num.fullmatch(r[c].strip()) for r in body) for c in range(ncol)]

        def fix_row(rm):
            cells = re.findall(r'<(td|th)([^>]*)>(.*?)</\1>', rm.group(1), flags=re.S)
            out = []
            for i, (tag, attrs, txt) in enumerate(cells):
                cls = ' class="num"' if 0 < i < ncol and isnum[i] else ''
                attrs = re.sub(r'\s*style="text-align:[^"]*"', '', attrs)
                out.append(f'<{tag}{attrs}{cls}>{txt}</{tag}>')
            return '<tr>' + ''.join(out) + '</tr>'
        return re.sub(r'<tr>(.*?)</tr>', fix_row, table, flags=re.S)
    html = re.sub(r'<table>.*?</table>', align, html, flags=re.S)
    html = html.replace("<p><strong>Ziyan Fan and Sawyer Faulkner</strong><br />",
                        '<p class="byline"><strong>Ziyan Fan and Sawyer Faulkner</strong><br />')
    # references section styling
    html = re.sub(r'(<h2>References</h2>)(.*?)(<h2>)', r'\1<div class="refs">\2</div>\3', html, flags=re.S)
    title = re.search(r"<h1>(.*?)</h1>", html).group(1)
    doc = (f'<!DOCTYPE html><html lang="en"><head><meta charset="utf-8"><title>{title}</title>'
           f"<style>{CSS}</style></head><body>{html}</body></html>")
    doc = re.sub(r'src="(?!/|https?:)([^"]+)"', lambda m: f'src="file://{os.path.join(PROJ, m.group(1))}"', doc)
    HTML = os.path.join(tempfile.mkdtemp(), "report.html")
    open(HTML, "w", encoding="utf-8").write(doc)
    subprocess.run([CHROME, "--headless=new", "--disable-gpu", "--no-pdf-header-footer",
                    f"--print-to-pdf={PDF}", "file://" + HTML], check=True,
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    print("wrote", PDF)


if __name__ == "__main__":
    main()
