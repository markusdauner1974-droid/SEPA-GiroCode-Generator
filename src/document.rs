use std::{ffi::OsStr, fs::File, io::Read, path::Path};
use image::{DynamicImage, GenericImageView};
use glib::translate::ToGlibPtr;
use crate::selection::{self, Word};

fn layout_text(tsv: &str) -> Result<String, String> {
    let mut words = Vec::new();
    let mut heights = Vec::new();
    let mut units = Vec::new();
    for row in tsv.lines().skip(1) {
        let f: Vec<_> = row.splitn(12,'\t').collect();
        if f.len()!=12 || f[0]!="5" || f[11].trim().is_empty() { continue; }
        let coords: Result<Vec<i32>,_> = f[6..10].iter().map(|s| s.parse()).collect();
        let v = coords.map_err(|_| "Ungültige OCR-Koordinaten.")?;
        words.push((v[1]+v[3]/2,v[0],v[2],f[11].trim()));
        heights.push(v[3]);
        units.push(v[2]/f[11].chars().count().max(1) as i32);
    }
    if words.is_empty() { return Ok(String::new()); }
    heights.sort(); units.sort(); words.sort();
    let tolerance = (heights[heights.len()/2]*65/100).max(1);
    let unit = (units[units.len()/2]*8/10).max(1);
    let mut text = String::new();
    let mut i = 0;
    while i<words.len() {
        let mut j=i+1;
        while j<words.len() && words[j].0-words[i].0<=tolerance { j+=1; }
        words[i..j].sort_by_key(|w| w.1);
        let mut line=String::new();
        let mut end=None;
        for &(_,x,width,word) in &words[i..j] {
            let spaces = if end.is_none() || x-end.unwrap_or(0)>3*unit {
                (x/unit-line.chars().count() as i32).max(if end.is_some(){2}else{0})
            } else {1};
            line.push_str(&" ".repeat(spaces as usize));
            line.push_str(word); end=Some(x+width);
        }
        text.push_str(&line); text.push('\n'); i=j;
    }
    Ok(text)
}

pub struct Page {
    pub image: DynamicImage,
    pub words: Vec<crate::selection::Word>,
}

fn pdf_text(page: &poppler::Page, width: f64, height: f64) -> Result<(String, Vec<Word>), String> {
    let Some(text) = page.text() else { return Ok((String::new(), Vec::new())); };
    let mut boxes = std::ptr::null_mut();
    let mut count = 0;
    // Poppler allocates one rectangle per character. Copy before freeing with GLib.
    let boxes = unsafe {
        poppler::ffi::poppler_page_get_text_layout(page.to_glib_none().0, &mut boxes, &mut count);
        let values = if boxes.is_null() {
            Vec::new()
        } else {
            std::slice::from_raw_parts(boxes, count as usize).to_vec()
        };
        glib::ffi::g_free(boxes.cast());
        values
    };
    if text.chars().count() != boxes.len() {
        return Ok((text.to_string(), Vec::new()));
    }

    let scale = 2100.0 / width.max(height);
    let mut tsv = format!("header\n1\t1\t0\t0\t0\t0\t0\t0\t{}\t{}\t-1\tpage\n",
        (width * scale).ceil(), (height * scale).ceil());
    let mut line = 1;
    let mut token = String::new();
    let mut bounds: Option<(f64, f64, f64, f64)> = None;
    let mut previous: Option<(f64, f64, f64)> = None;
    for (ch, rect) in text.chars().zip(boxes).chain(std::iter::once(('\n', poppler::ffi::PopplerRectangle {
        x1: 0., y1: 0., x2: 0., y2: 0.,
    }))) {
        // Poppler sometimes returns adjacent columns without a separating
        // character. Split a word when the glyphs jump to another line or column.
        let height = (rect.y2 - rect.y1).max(1.);
        let y = (rect.y1 + rect.y2) / 2.;
        let crossed_gap = previous.is_some_and(|(right, center, prev_height)| {
            let size = height.max(prev_height);
            rect.x1 - right > size * 0.85 || (y - center).abs() > size * 0.7
        });
        if ch.is_whitespace() || crossed_gap {
            if let Some((x1, y1, x2, y2)) = bounds.take() {
                use std::fmt::Write;
                writeln!(tsv, "5\t1\t0\t0\t{line}\t0\t{}\t{}\t{}\t{}\t100\t{token}",
                    (x1 * scale).round(), (y1 * scale).round(),
                    ((x2 - x1) * scale).round(), ((y2 - y1) * scale).round()).unwrap();
                token.clear();
            }
        }
        if ch.is_whitespace() {
            previous = None;
            if ch == '\n' { line += 1; }
            continue;
        }
        token.push(ch);
        bounds = Some(match bounds {
            Some((x1, y1, x2, y2)) => (x1.min(rect.x1), y1.min(rect.y1), x2.max(rect.x2), y2.max(rect.y2)),
            None => (rect.x1, rect.y1, rect.x2, rect.y2),
        });
        previous = Some((rect.x2, y, height));
    }
    Ok((layout_text(&tsv)?, selection::words(&tsv)))
}

fn render(page: &poppler::Page, width: f64, height: f64, long_edge: f64) -> Result<DynamicImage, String> {
    if !(width.is_finite() && height.is_finite() && width > 0. && height > 0.) {
        return Err("Ungültige PDF-Seitengröße.".into());
    }
    let scale = long_edge / width.max(height);
    let surface = cairo::ImageSurface::create(cairo::Format::Rgb24,
        (width * scale).ceil() as i32, (height * scale).ceil() as i32).map_err(|e| e.to_string())?;
    let context = cairo::Context::new(&surface).map_err(|e| e.to_string())?;
    context.set_source_rgb(1., 1., 1.);
    context.paint().map_err(|e| e.to_string())?;
    context.scale(scale, scale);
    page.render(&context);
    let mut bytes = Vec::new();
    surface.write_to_png(&mut bytes).map_err(|e| e.to_string())?;
    image::load_from_memory(&bytes).map_err(|e| e.to_string())
}

fn is_pdf(path: &Path) -> bool {
    if path.extension().and_then(OsStr::to_str).is_some_and(|s| s.eq_ignore_ascii_case("pdf")) {
        return true;
    }
    let mut header = [0u8; 4];
    if let Ok(mut file) = File::open(path) {
        if file.read_exact(&mut header).is_ok() && &header == b"%PDF" {
            return true;
        }
    }
    false
}

// Reads an image file without relying on its file name: the format is guessed
// from the content, matching what the Plasma window accepts (extensionless
// PNG/JPEG files dropped from a mail client have no usable suffix).
fn decode_image(path: &Path) -> Result<DynamicImage, String> {
    use image::ImageDecoder;
    let mut decoder = image::ImageReader::open(path).map_err(|e| e.to_string())?
        .with_guessed_format().map_err(|e| e.to_string())?
        .into_decoder().map_err(|e| e.to_string())?;
    let orientation = decoder.orientation().map_err(|e| e.to_string())?;
    let mut image = DynamicImage::from_decoder(decoder).map_err(|e| e.to_string())?;
    image.apply_orientation(orientation);
    Ok(image)
}

pub fn load(path: &Path, force_ocr: bool) -> Result<(Vec<Page>, String), String> {
    let path = path.canonicalize().map_err(|e| e.to_string())?;
    let mut pages = Vec::new();
    let mut text = String::new();
    let mut ocr = None;
    if is_pdf(&path) {
        let uri = glib::filename_to_uri(&path, None).map_err(|e| e.to_string())?;
        let doc = poppler::Document::from_file(uri.as_str(), None).map_err(|e| e.to_string())?;
        for index in 0..doc.n_pages() {
            let page = doc.page(index).ok_or_else(|| format!("PDF-Seite {} fehlt.", index + 1))?;
            let (width, height) = page.size();
            let (embedded_text, embedded_words) = if force_ocr {
                (String::new(), Vec::new())
            } else {
                pdf_text(&page, width, height)?
            };
            let needs_ocr = force_ocr || embedded_text.trim().chars().count() < 24;
            let image = render(&page, width, height, if needs_ocr { 3200. } else { 2100. })?;
            let (part, words) = if needs_ocr {
                recognize(&mut ocr, &image)?
            } else {
                (embedded_text, embedded_words)
            };
            text.push_str(&part);
            text.push('\n');
            pages.push(Page { image, words });
        }
    } else {
        let mut image = decode_image(&path)?;
        let (width, height) = image.dimensions();
        let long = width.max(height);
        if long > 3200 {
            image = image.thumbnail(3200, 3200);
        } else if long < 1600 {
            let target = (long * 2).clamp(1600, 3200);
            image = image.resize(target, target, image::imageops::FilterType::Lanczos3);
        }
        let (part, words) = recognize(&mut ocr, &image)?;
        text = part;
        pages.push(Page { image, words });
    }
    if pages.is_empty() { return Err("Keine lesbare Seite gefunden.".into()); }
    Ok((pages, text))
}

fn recognize(engine: &mut Option<crate::ocr::Engine>, image: &DynamicImage) -> Result<(String, Vec<Word>), String> {
    if engine.is_none() { *engine = Some(crate::ocr::Engine::new()?); }
    let tsv = engine.as_mut().unwrap().recognize(image)?;
    Ok((layout_text(&tsv)?, selection::words(&tsv)))
}

#[cfg(test)]
mod library_tests {
    use super::*;

    #[test]
    fn poppler_reads_pdf_text_and_positions() {
        let surface = cairo::PdfSurface::for_stream(600., 400., Vec::new()).unwrap();
        let cr = cairo::Context::new(&surface).unwrap();
        cr.set_font_size(16.);
        cr.move_to(36., 48.);
        cr.show_text("Kunde").unwrap();
        cr.move_to(300., 48.);
        cr.show_text("Beispiel GmbH").unwrap();
        cr.show_page().unwrap();
        let pdf = *surface.finish_output_stream().unwrap().downcast::<Vec<u8>>().unwrap();
        let doc = poppler::Document::from_data(&pdf, None).unwrap();
        let page = doc.page(0).unwrap();
        let (width, height) = page.size();
        let (text, words) = pdf_text(&page, width, height).unwrap();
        assert!(text.lines().any(|line| line.contains("Kunde") && line.contains("Beispiel GmbH")));
        let word = words.iter().find(|word| word.text == "Beispiel").unwrap();
        assert!((word.bounds.min.x - 0.5).abs() < 0.02);
        assert_eq!(render(&page, width, height, 2100.).unwrap().width(), 2100);
    }

    #[test]
    fn reads_amount_at_right_edge_of_invoice() {
        let surface = cairo::PdfSurface::for_stream(600., 400., Vec::new()).unwrap();
        let cr = cairo::Context::new(&surface).unwrap();
        cr.set_font_size(12.);
        for (x, y, text) in [
            (25., 32., "Musterkunde"),
            (300., 32., "Muster Steuerberatungsgesellschaft"),
            (300., 48., "GmbH & Co. KG"),
            (300., 70., "USt-ID: TEST"),
            (300., 110., "Rechnung"),
            (300., 140., "Rechnungsnummer:"),
            (520., 140., "2026/0123"),
            (25., 200., "Rechnungssumme netto"),
            (540., 200., "42,00"),
            (25., 222., "Zu zahlender Betrag"),
            (540., 222., "49,98"),
            (25., 290., "Musterbank IBAN: DE89370400440532013000 BIC: COBADEFFXXX"),
        ] {
            cr.move_to(x, y);
            cr.show_text(text).unwrap();
        }
        cr.show_page().unwrap();
        let pdf = *surface.finish_output_stream().unwrap().downcast::<Vec<u8>>().unwrap();
        let doc = poppler::Document::from_data(&pdf, None).unwrap();
        let (text, _) = pdf_text(&doc.page(0).unwrap(), 600., 400.).unwrap();
        let (payment, _) = crate::payment::extract(&text);
        assert_eq!(payment.name, "Muster Steuerberatungsgesellschaft GmbH & Co. KG", "{text}");
        assert_eq!(payment.iban, "DE89370400440532013000", "{text}");
        assert_eq!(payment.bic, "COBADEFFXXX", "{text}");
        assert_eq!(payment.amount, "49,98", "{text}");
        assert_eq!(payment.purpose, "Rechnung 2026/0123", "{text}");
    }

    #[test]
    fn tesseract_reads_pale_red_and_blue_text_with_positions() {
        let surface = cairo::ImageSurface::create(cairo::Format::Rgb24, 1050, 260).unwrap();
        let cr = cairo::Context::new(&surface).unwrap();
        cr.set_source_rgb(1., 1., 1.);
        cr.paint().unwrap();
        cr.set_font_size(53.);
        cr.set_source_rgb(0.96, 0.83, 0.81);
        cr.move_to(25., 95.);
        cr.show_text("Muster Heiztechnik").unwrap();
        cr.set_source_rgb(0.77, 0.90, 0.97);
        cr.move_to(25., 191.);
        cr.show_text("Muster Abrechnung").unwrap();
        let mut bytes = Vec::new();
        surface.write_to_png(&mut bytes).unwrap();
        let image = image::load_from_memory(&bytes).unwrap();
        let (text, words) = recognize(&mut None, &image).unwrap();
        assert!(text.contains("Muster Heiztechnik"), "{text:?}");
        assert!(text.contains("Muster Abrechnung"), "{text:?}");
        assert!(words.iter().any(|word| word.text == "Heiztechnik" && word.bounds.is_positive()));
    }

    fn temp_image_path(name: &str) -> std::path::PathBuf {
        std::env::temp_dir().join(format!("giro-{}-{}", std::process::id(), name))
    }

    #[test]
    fn reads_extensionless_png_without_file_extension() {
        let surface = cairo::ImageSurface::create(cairo::Format::Rgb24, 530, 120).unwrap();
        let cr = cairo::Context::new(&surface).unwrap();
        cr.set_source_rgb(1., 1., 1.);
        cr.paint().unwrap();
        cr.set_source_rgb(0., 0., 0.);
        cr.set_font_size(46.);
        cr.move_to(20., 80.);
        cr.show_text("Rechnung 123").unwrap();
        let mut bytes = Vec::new();
        surface.write_to_png(&mut bytes).unwrap();
        let path = temp_image_path("rechnung-png");
        assert!(path.extension().is_none());
        std::fs::write(&path, &bytes).unwrap();
        assert!(!is_pdf(&path));
        let (pages, text) = load(&path, false).unwrap();
        std::fs::remove_file(&path).ok();
        assert!(text.contains("Rechnung 123"), "{text:?}");
        assert_eq!(pages.len(), 1);
        assert!(pages[0].image.width() > 0);
    }

    #[test]
    fn reads_extensionless_jpeg_without_file_extension() {
        let surface = cairo::ImageSurface::create(cairo::Format::Rgb24, 530, 120).unwrap();
        let cr = cairo::Context::new(&surface).unwrap();
        cr.set_source_rgb(1., 1., 1.);
        cr.paint().unwrap();
        cr.set_source_rgb(0., 0., 0.);
        cr.set_font_size(46.);
        cr.move_to(20., 80.);
        cr.show_text("Rechnung 123").unwrap();
        let mut png = Vec::new();
        surface.write_to_png(&mut png).unwrap();
        let image = image::load_from_memory(&png).unwrap();
        let mut jpeg = Vec::new();
        image::codecs::jpeg::JpegEncoder::new_with_quality(&mut std::io::Cursor::new(&mut jpeg), 92)
            .encode_image(&image).unwrap();
        let path = temp_image_path("rechnung-jpeg");
        assert!(path.extension().is_none());
        std::fs::write(&path, &jpeg).unwrap();
        assert!(!is_pdf(&path));
        let (pages, text) = load(&path, false).unwrap();
        std::fs::remove_file(&path).ok();
        assert!(text.contains("Rechnung 123"), "{text:?}");
        assert_eq!(pages.len(), 1);
        assert!(pages[0].image.width() > 0);
    }

    #[test]
    fn tesseract_reads_image_text_and_positions() {
        let surface = cairo::ImageSurface::create(cairo::Format::Rgb24, 530, 120).unwrap();
        let cr = cairo::Context::new(&surface).unwrap();
        cr.set_source_rgb(1., 1., 1.);
        cr.paint().unwrap();
        cr.set_source_rgb(0., 0., 0.);
        cr.set_font_size(46.);
        cr.move_to(20., 80.);
        cr.show_text("Rechnung 123").unwrap();
        let mut bytes = Vec::new();
        surface.write_to_png(&mut bytes).unwrap();
        let image = image::load_from_memory(&bytes).unwrap();
        let (text, words) = recognize(&mut None, &image).unwrap();
        assert!(text.contains("Rechnung 123"), "{text:?}");
        assert!(words.iter().any(|word| word.text == "123" && word.bounds.is_positive()));
    }

    #[test]
    fn reads_payment_from_small_invoice_image() {
        let surface = cairo::ImageSurface::create(cairo::Format::Rgb24, 800, 700).unwrap();
        let cr = cairo::Context::new(&surface).unwrap();
        cr.set_source_rgb(1., 1., 1.);
        cr.paint().unwrap();
        cr.set_source_rgb(0., 0., 0.);
        cr.set_font_size(22.);
        for (x, y, text) in [
            (20., 40., "Blumen Bierbach GmbH, Brauerstrasse 1, 74523 Schwabisch Hall"),
            (20., 90., "Rechnungsnummer: RE260805"),
            (20., 160., "Leistung"),
            (300., 160., "EUR"),
            (20., 200., "Gesamtbetrag*"),
            (300., 200., "485,00"),
            (20., 280., "IBAN: DE22 6229 0110 0172 5260 00"),
            (20., 320., "BIC: GENODES1SHA"),
        ] {
            cr.move_to(x, y);
            cr.show_text(text).unwrap();
        }
        let mut bytes = Vec::new();
        surface.write_to_png(&mut bytes).unwrap();
        let path = temp_image_path("small-invoice");
        std::fs::write(&path, &bytes).unwrap();
        let (pages, text) = load(&path, false).unwrap();
        std::fs::remove_file(&path).ok();
        let (payment, _) = crate::payment::extract(&text);
        assert_eq!(payment.name, "Blumen Bierbach GmbH", "{text}");
        assert_eq!(payment.iban, "DE22622901100172526000", "{text}");
        assert_eq!(payment.bic, "GENODES1SHA", "{text}");
        assert_eq!(payment.amount, "485,00", "{text}");
        assert_eq!(payment.invoice_number, "RE260805", "{text}");
        assert!(pages[0].image.width().max(pages[0].image.height()) >= 1600,
            "small image should be upscaled, got {}x{}", pages[0].image.width(), pages[0].image.height());
    }

    #[test]
    fn copies_iban_line_from_invoice_image() {
        let surface = cairo::ImageSurface::create(cairo::Format::Rgb24, 520, 120).unwrap();
        let cr = cairo::Context::new(&surface).unwrap();
        cr.set_source_rgb(1., 1., 1.);
        cr.paint().unwrap();
        cr.set_source_rgb(0., 0., 0.);
        cr.set_font_size(22.);
        cr.move_to(20., 80.);
        cr.show_text("IBAN: DE22 6229 0110 0172 5260 00").unwrap();
        let mut bytes = Vec::new();
        surface.write_to_png(&mut bytes).unwrap();
        let path = temp_image_path("iban-line");
        std::fs::write(&path, &bytes).unwrap();
        let (pages, text) = load(&path, false).unwrap();
        std::fs::remove_file(&path).ok();
        assert!(text.contains("IBAN") && text.contains("DE22"), "{text}");
        let area = emath::Rect::from_min_max(emath::pos2(0.0, 0.4), emath::pos2(1.0, 0.9));
        let copied = crate::selection::selected_text(&pages[0].words, area);
        assert!(copied.contains("IBAN") && copied.contains("DE22"), "{copied}");
    }

    #[test]
    fn load_keeps_pale_red_and_blue_text_readable() {
        let surface = cairo::ImageSurface::create(cairo::Format::Rgb24, 800, 260).unwrap();
        let cr = cairo::Context::new(&surface).unwrap();
        cr.set_source_rgb(1., 1., 1.);
        cr.paint().unwrap();
        cr.set_font_size(34.);
        cr.set_source_rgb(0.96, 0.83, 0.81);
        cr.move_to(25., 95.);
        cr.show_text("Muster Heiztechnik").unwrap();
        cr.set_source_rgb(0.77, 0.90, 0.97);
        cr.move_to(25., 191.);
        cr.show_text("Muster Abrechnung").unwrap();
        let mut bytes = Vec::new();
        surface.write_to_png(&mut bytes).unwrap();
        let path = temp_image_path("pale-red-blue");
        std::fs::write(&path, &bytes).unwrap();
        let (pages, text) = load(&path, false).unwrap();
        std::fs::remove_file(&path).ok();
        assert!(text.contains("Muster Heiztechnik"), "{text:?}");
        assert!(text.contains("Muster Abrechnung"), "{text:?}");
        assert!(pages[0].image.width().max(pages[0].image.height()) >= 1600,
            "small image should be upscaled, got {}x{}", pages[0].image.width(), pages[0].image.height());
    }

    #[test]
    fn skips_upscaling_for_large_images_but_downscales_huge_ones() {
        // 2000 px long edge: keep as-is, no wasteful upscaling.
        let surface = cairo::ImageSurface::create(cairo::Format::Rgb24, 2000, 1200).unwrap();
        let cr = cairo::Context::new(&surface).unwrap();
        cr.set_source_rgb(1., 1., 1.);
        cr.paint().unwrap();
        cr.set_source_rgb(0., 0., 0.);
        cr.set_font_size(46.);
        cr.move_to(20., 80.);
        cr.show_text("Rechnung 123").unwrap();
        let mut bytes = Vec::new();
        surface.write_to_png(&mut bytes).unwrap();
        let path = temp_image_path("large-no-upscale");
        std::fs::write(&path, &bytes).unwrap();
        let (pages, text) = load(&path, false).unwrap();
        std::fs::remove_file(&path).ok();
        let long = pages[0].image.width().max(pages[0].image.height());
        assert_eq!(long, 2000, "image with 2000 px long edge should stay unchanged, got {long}");
        assert!(text.contains("Rechnung 123"), "{text:?}");

        // 3600 px long edge: still downscale to 3200.
        let surface = cairo::ImageSurface::create(cairo::Format::Rgb24, 3600, 1200).unwrap();
        let cr = cairo::Context::new(&surface).unwrap();
        cr.set_source_rgb(1., 1., 1.);
        cr.paint().unwrap();
        cr.set_source_rgb(0., 0., 0.);
        cr.set_font_size(46.);
        cr.move_to(20., 80.);
        cr.show_text("Rechnung 456").unwrap();
        let mut bytes = Vec::new();
        surface.write_to_png(&mut bytes).unwrap();
        let path = temp_image_path("huge-downscale");
        std::fs::write(&path, &bytes).unwrap();
        let (pages, text) = load(&path, false).unwrap();
        std::fs::remove_file(&path).ok();
        let long = pages[0].image.width().max(pages[0].image.height());
        assert_eq!(long, 3200, "image with 3600 px long edge should downscale to 3200, got {long}");
        assert!(text.contains("Rechnung 456"), "{text:?}");
    }

    #[test]
    fn extracts_issuer_from_bildschirmfoto_20270101_184010() {
        let path = std::path::Path::new("/home/markus/Bilder/Bildschirmfotos/Bildschirmfoto_20270101_184010");
        if !path.exists() { return; }
        let (_, text) = load(path, false).unwrap();
        let (payment, _) = crate::payment::extract(&text);
        assert_eq!(payment.name, "Blumen Bierbach GmbH", "{text}");
    }
}
