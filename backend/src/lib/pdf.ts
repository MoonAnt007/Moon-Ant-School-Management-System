import PDFDocument from 'pdfkit';

export type PdfColumn = {
  header: string;
  width: number;
  align?: 'left' | 'center' | 'right';
};

const PAGE_MARGIN = 40;

/** Fetches a logo image (PNG/JPEG only — pdfkit's supported formats) with a
 * short timeout, returning null on any failure so a broken/slow/unsupported
 * school logo URL never blocks report generation. */
export async function fetchLogoBuffer(url: string | null | undefined): Promise<Buffer | null> {
  if (!url) return null;
  try {
    const res = await fetch(url, { signal: AbortSignal.timeout(4000) });
    if (!res.ok) return null;
    const contentType = res.headers.get('content-type') ?? '';
    if (!contentType.includes('png') && !contentType.includes('jpeg') && !contentType.includes('jpg')) return null;
    return Buffer.from(await res.arrayBuffer());
  } catch {
    return null;
  }
}

/** Draws a bordered table starting at the document's current Y position,
 * repeating the header row and re-applying [afterPageBreak] whenever a page
 * break is needed — so a report with many students automatically continues
 * onto additional pages instead of overflowing, and the header context
 * (school/class/period block) reappears on each continuation page. */
export function drawTable(
  doc: PDFKit.PDFDocument,
  columns: PdfColumn[],
  rows: string[][],
  opts: { afterPageBreak?: () => number } = {},
): void {
  const rowPaddingY = 6;
  const fontSize = 9;
  doc.font('Helvetica').fontSize(fontSize);

  const tableLeft = doc.page.margins.left;
  const tableWidth = columns.reduce((sum, c) => sum + c.width, 0);
  // Reserve room for the page-number footer stampPageNumbers() draws just
  // above the bottom margin, so a full last row never collides with it.
  const pageBottom = doc.page.height - doc.page.margins.bottom - 20;

  function drawHeaderRow(y: number): number {
    doc.font('Helvetica-Bold').fontSize(fontSize);
    const headerHeight = 22;
    doc.rect(tableLeft, y, tableWidth, headerHeight).fill('#2C5DA8');
    let x = tableLeft;
    doc.fillColor('#FFFFFF');
    for (const col of columns) {
      doc.text(col.header, x + 4, y + 6, { width: col.width - 8, align: col.align ?? 'left' });
      x += col.width;
    }
    doc.fillColor('#000000');
    doc.font('Helvetica').fontSize(fontSize);
    return y + headerHeight;
  }

  let y = drawHeaderRow(doc.y);

  rows.forEach((row, rowIndex) => {
    const cellHeights = row.map((text, i) => doc.heightOfString(text, { width: columns[i].width - 8 }));
    const rowHeight = Math.max(...cellHeights) + rowPaddingY * 2;

    if (y + rowHeight > pageBottom) {
      doc.addPage();
      const startY = opts.afterPageBreak ? opts.afterPageBreak() : doc.page.margins.top;
      y = drawHeaderRow(startY);
    }

    if (rowIndex % 2 === 1) {
      doc.rect(tableLeft, y, tableWidth, rowHeight).fill('#F2F5FA');
      doc.fillColor('#000000');
    }

    let x = tableLeft;
    for (let i = 0; i < row.length; i++) {
      doc.text(row[i], x + 4, y + rowPaddingY, { width: columns[i].width - 8, align: columns[i].align ?? 'left' });
      x += columns[i].width;
    }
    doc
      .moveTo(tableLeft, y + rowHeight)
      .lineTo(tableLeft + tableWidth, y + rowHeight)
      .strokeColor('#DDDDDD')
      .stroke();

    y += rowHeight;
  });

  doc.y = y + 10;
}

/** Stamps "Page X of Y" bottom-center on every page. Must be called once,
 * after all content is drawn and doc.bufferPages was enabled — the total
 * page count isn't known until the whole document is built. */
export function stampPageNumbers(doc: PDFKit.PDFDocument): void {
  const range = doc.bufferedPageRange();
  for (let i = range.start; i < range.start + range.count; i++) {
    doc.switchToPage(i);
    // Must stay inside doc.page.height - margins.bottom: PDFKit's .text()
    // triggers its own auto-pagination whenever the given y falls past that
    // boundary, even with explicit x/y coordinates — placing this 12pt below
    // it (as if the margin were empty page real estate) silently appended a
    // trailing blank page on every render.
    const bottom = doc.page.height - doc.page.margins.bottom - 15;
    doc
      .font('Helvetica')
      .fontSize(8)
      .fillColor('#888888')
      .text(`Page ${i + 1 - range.start} of ${range.count}`, doc.page.margins.left, bottom, {
        width: doc.page.width - doc.page.margins.left - doc.page.margins.right,
        align: 'center',
      });
  }
}

export function newAttendanceReportDoc(): PDFKit.PDFDocument {
  return new PDFDocument({ size: 'A4', margin: PAGE_MARGIN, bufferPages: true });
}
