# MuCraft for .NET

MuCraft reads, draws, changes, signs and converts documents (PDF, Word, Excel, PowerPoint, OpenDocument, iWork, HTML, Markdown, EPUB, PostScript, CorelDRAW, Visio, images and many others) in place of MuPDF and Gotenberg: what `mutool` and PyMuPDF do with documents, and what Gotenberg answers over HTTP, faster than both ([numbers](https://github.com/portable-document-format/MuCraft/blob/main/docs/performance.md)). It is written in Rust with nothing but `std`, under the MIT licence, and clean-room: from the public specifications, with no code of MuPDF read or ported.

| Part | What it is |
|---|---|
| [MuCraft](https://github.com/portable-document-format/MuCraft) | the library, for Rust and C, and the program `mucraft`, which does what `mutool` does |
| [mucraft-server](https://github.com/portable-document-format/mucraft-server) | the routes of Gotenberg and the operations of MuPDF's tools over HTTP; the image `nbkabdulaxadov/mucraft-server` |
| [mucraft-python](https://github.com/portable-document-format/mucraft-python) | for Python, with the names of PyMuPDF: `pip install mucraft` |
| [mucraft-csharp](https://github.com/portable-document-format/mucraft-csharp) | for .NET: `dotnet add package MuCraft` |

This is the package for .NET 8, 9, 10 and 11, also with Native AOT: one package without dependencies. Documents open, draw and give their text, and every operation of MuCraft works on them ([changing PDF files](#changing-pdf-files)).

```sh
dotnet add package MuCraft
```

For Linux (glibc 2.28 and later, or musl) and Windows, on x64 and ARM64. macOS comes with a later release.

```csharp
using MuCraft;

using var doc = Document.Open("letter.docx");
Console.WriteLine(doc.GetText());
using (var page = doc[0])
using (var picture = page.Render(dpi: 150))
    picture.Save("page.png");
doc.Save("letter.pdf");
```

## Changing PDF files

Everything that the command line does to PDF files works here too, with the same names and options:

```csharp
using var doc = Document.Open("contract.pdf");
doc.Apply(new("stamp-text") { ["text"] = "Page {page} of {pages}", ["position"] = "bottom", ["y"] = 20 })
   .Apply(new("sign") { ["certificatePassword"] = "…", Files = { ["certificate"] = "me.p12" } });
doc.Save("signed.pdf");

byte[] all = Pdf.Merge("a.pdf", "b.docx", "c.png");
foreach (var part in Pdf.Run(new Operation("split") { ["every"] = 1 }, "a.pdf"))
    part.Save("parts");
```

`Pdf.Operations` lists all of them. Selections of pages in options count from 1: `"1-3,7"`, `"2-"`, `"odd"`, `"last"`; the indexer of a document counts from 0.

## Web pages

```csharp
using var timeout = new CancellationTokenSource(TimeSpan.FromSeconds(30));
using var doc = Document.Open(html, "report.html", new()
{
    PageSize = "A4",
    Load = address => files.TryGetValue(address, out var file) ? file : null,
}, timeout.Token);
doc.Save("report.pdf");
```

`html` is the page as bytes. `Load` reads what it names: style sheets, pictures, fonts and scripts, by their address as the page has it (`css/site.css`, `https://example.com/logo.png`). Without it, a page opened by its path has the files beside it, and one in memory has none; nothing is ever read from the network. `Screen = true` makes the page look as on a screen, without its rules for print.

## Memory and threads

`Pixmap.Pixels`, `Pixmap.Row` and `Document.Data` are spans over the memory of the library, without a copy; they are valid until the object is disposed. All classes can be used from several threads at once, so `Parallel.For` draws pages in parallel.

`ToPdf`, `Save`, `Apply` and `Pdf.Run` take an `IProgress<(int Done, int Total)>` and a `CancellationToken`. `Document.Open` takes a `CancellationToken`, too: that is where a web page or an office document is laid out, so most of the time goes there.

Failures are `MuCraftException` with a kind in `Error`; cancelled work throws `OperationCanceledException`, a page that is not there `ArgumentOutOfRangeException`.

## Fonts

Text of documents that bring no fonts is drawn with those of the system. Where there are none, as in small containers, the library has Liberation (with the widths of Arial, Times New Roman and Courier New) and DejaVu Sans itself; for Chinese, Japanese and Korean install one, such as `fonts-noto-cjk`.

## Building

The package has the library of [MuCraft](https://github.com/portable-document-format/MuCraft), which is written in Rust:

```sh
git clone https://github.com/portable-document-format/MuCraft ../MuCraft
(cd ../MuCraft && cargo build --release -p mucraft-capi)
./test.sh                          # opens, draws, merges, signs and converts
```

`MUCRAFT_LIB` names a library that is elsewhere; programs that use the package can say so, too. `./pack.sh ARCHIVE...` makes `dist/MuCraft.VERSION.nupkg` from the archives of a release of MuCraft, one for each platform.

A library for Linux works with the glibc of the system that it was built in, and newer ones. One built on a new desktop does not load in the older system of a container (`version 'GLIBC_2.39' not found`); in the archives of MuCraft it is built in an old one. To make such an archive for Linux on x64 and the package with it:

```sh
cd ../MuCraft
docker run --rm -v "$PWD:/src" -w /src quay.io/pypa/manylinux_2_28_x86_64 sh -ec '
    curl -sSf https://sh.rustup.rs | sh -s -- -y --profile minimal && . ~/.cargo/env
    tools/release.sh linux-x64'
cd ../mucraft-csharp
./pack.sh ../MuCraft/dist/mucraft-*-linux-x64.tar.gz     # for glibc 2.28 and later
```

`tools/release.sh linux-musl-x64` in `rust:1-alpine` makes the archive for Alpine.
