package com.kasku.app.kasku

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.RectF
import android.graphics.Typeface
import android.graphics.pdf.PdfDocument
import java.io.ByteArrayOutputStream

object PdfReportGenerator {
    private const val PAGE_WIDTH = 595 // A4 width in pt
    private const val PAGE_HEIGHT = 842 // A4 height in pt
    private const val MARGIN = 36f
    private const val CONTENT_WIDTH = PAGE_WIDTH - (MARGIN * 2)

    fun generate(
        context: Context,
        title: String,
        profileName: String,
        periodLabel: String,
        generatedAt: String,
        summaryLines: List<Pair<String, String>>,
        headers: List<String>,
        rows: List<List<String>>,
        columnWeights: List<Float>,
    ): ByteArray {
        val doc = PdfDocument()
        val logo = BitmapFactory.decodeResource(context.resources, R.mipmap.ic_launcher)

        val paint = Paint(Paint.ANTI_ALIAS_FLAG)
        val titlePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.parseColor("#0F172A")
            textSize = 18f
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        }
        val subtitlePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.parseColor("#475569")
            textSize = 10.5f
        }
        val sectionPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.parseColor("#0F766E")
            textSize = 11.5f
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        }
        val cellPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.parseColor("#1E293B")
            textSize = 9.5f
        }
        val headerTextPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.WHITE
            textSize = 9.5f
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        }
        val footerPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.parseColor("#64748B")
            textSize = 8.5f
        }

        val totalWeight = columnWeights.sum().coerceAtLeast(1f)
        val colWidths = columnWeights.map { (it / totalWeight) * CONTENT_WIDTH }

        var pageNumber = 1
        var pageInfo = PdfDocument.PageInfo.Builder(PAGE_WIDTH, PAGE_HEIGHT, pageNumber).create()
        var page = doc.startPage(pageInfo)
        var canvas = page.canvas
        var y = MARGIN

        fun drawFooter(c: Canvas, pNum: Int) {
            paint.color = Color.parseColor("#E2E8F0")
            paint.strokeWidth = 1f
            c.drawLine(MARGIN, PAGE_HEIGHT - 38f, PAGE_WIDTH - MARGIN, PAGE_HEIGHT - 38f, paint)
            c.drawText("Dibuat dengan Kasku v2.0.0 • $generatedAt", MARGIN, PAGE_HEIGHT - 22f, footerPaint)
            val pageText = "Halaman $pNum"
            val tw = footerPaint.measureText(pageText)
            c.drawText(pageText, PAGE_WIDTH - MARGIN - tw, PAGE_HEIGHT - 22f, footerPaint)
        }

        fun drawTableHeader() {
            val headerHeight = 24f
            paint.color = Color.parseColor("#0F766E")
            canvas.drawRoundRect(
                RectF(MARGIN, y, PAGE_WIDTH - MARGIN, y + headerHeight),
                4f,
                4f,
                paint
            )
            var x = MARGIN + 6f
            for (i in headers.indices) {
                canvas.drawText(truncateText(headers[i], headerTextPaint, colWidths[i] - 10f), x, y + 15.5f, headerTextPaint)
                x += colWidths[i]
            }
            y += headerHeight
        }

        fun startNewPage() {
            drawFooter(canvas, pageNumber)
            doc.finishPage(page)
            pageNumber++
            pageInfo = PdfDocument.PageInfo.Builder(PAGE_WIDTH, PAGE_HEIGHT, pageNumber).create()
            page = doc.startPage(pageInfo)
            canvas = page.canvas
            y = MARGIN
            drawTableHeader()
        }

        // --- Header / Kop Laporan ---
        val headerBg = RectF(MARGIN, y, PAGE_WIDTH - MARGIN, y + 72f)
        paint.color = Color.parseColor("#F0FDFA")
        canvas.drawRoundRect(headerBg, 8f, 8f, paint)
        paint.style = Paint.Style.STROKE
        paint.color = Color.parseColor("#99F6E4")
        paint.strokeWidth = 1f
        canvas.drawRoundRect(headerBg, 8f, 8f, paint)
        paint.style = Paint.Style.FILL

        val logoSize = 48
        if (logo != null) {
            val scaledLogo = Bitmap.createScaledBitmap(logo, logoSize, logoSize, true)
            canvas.drawBitmap(scaledLogo, MARGIN + 12f, y + 12f, null)
        }

        val textStartX = MARGIN + 12f + logoSize + 14f
        canvas.drawText(profileName.uppercase(), textStartX, y + 28f, titlePaint)
        canvas.drawText(title, textStartX, y + 46f, sectionPaint)
        canvas.drawText("Periode: $periodLabel  •  Dicetak: $generatedAt", textStartX, y + 61f, subtitlePaint)
        y += 88f

        // --- Summary Boxes ---
        if (summaryLines.isNotEmpty()) {
            val boxCols = summaryLines.size.coerceAtMost(4)
            val gap = 8f
            val boxWidth = (CONTENT_WIDTH - gap * (boxCols - 1)) / boxCols
            val boxHeight = 46f
            for (i in 0 until boxCols) {
                val (label, value) = summaryLines[i]
                val left = MARGIN + i * (boxWidth + gap)
                val rect = RectF(left, y, left + boxWidth, y + boxHeight)
                paint.color = Color.parseColor("#F8FAFC")
                canvas.drawRoundRect(rect, 6f, 6f, paint)
                paint.style = Paint.Style.STROKE
                paint.color = Color.parseColor("#E2E8F0")
                canvas.drawRoundRect(rect, 6f, 6f, paint)
                paint.style = Paint.Style.FILL

                canvas.drawText(truncateText(label, subtitlePaint, boxWidth - 12f), left + 8f, y + 17f, subtitlePaint)
                val valPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                    color = Color.parseColor("#0F172A")
                    textSize = 11f
                    typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
                }
                canvas.drawText(truncateText(value, valPaint, boxWidth - 12f), left + 8f, y + 35f, valPaint)
            }
            y += boxHeight + 16f
        }

        // --- Table Title & Rows ---
        canvas.drawText("Rincian Data", MARGIN, y, sectionPaint)
        y += 8f
        drawTableHeader()

        val rowHeight = 22f
        val maxY = PAGE_HEIGHT - 56f

        if (rows.isEmpty()) {
            canvas.drawText("Belum ada data pada periode ini.", MARGIN + 6f, y + 16f, subtitlePaint)
        } else {
            for (idx in rows.indices) {
                if (y + rowHeight > maxY) {
                    startNewPage()
                }
                val row = rows[idx]
                if (idx % 2 == 1) {
                    paint.color = Color.parseColor("#F8FAFC")
                    canvas.drawRect(MARGIN, y, PAGE_WIDTH - MARGIN, y + rowHeight, paint)
                }
                var x = MARGIN + 6f
                for (cIdx in headers.indices) {
                    val value = if (cIdx < row.size) row[cIdx] else ""
                    canvas.drawText(truncateText(value, cellPaint, colWidths[cIdx] - 10f), x, y + 14.5f, cellPaint)
                    x += colWidths[cIdx]
                }
                paint.color = Color.parseColor("#E2E8F0")
                paint.strokeWidth = 0.5f
                canvas.drawLine(MARGIN, y + rowHeight, PAGE_WIDTH - MARGIN, y + rowHeight, paint)
                y += rowHeight
            }
        }

        drawFooter(canvas, pageNumber)
        doc.finishPage(page)

        val out = ByteArrayOutputStream()
        doc.writeTo(out)
        doc.close()
        return out.toByteArray()
    }

    private fun truncateText(text: String, paint: Paint, maxWidth: Float): String {
        if (paint.measureText(text) <= maxWidth) return text
        var end = text.length
        while (end > 1 && paint.measureText(text.substring(0, end) + "...") > maxWidth) {
            end--
        }
        return if (end <= 1) text.take(1) else text.substring(0, end) + "..."
    }
}
