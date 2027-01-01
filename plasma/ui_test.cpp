#define GIRO_UI_TEST
#include "main.cpp"

#include <QClipboard>
#include <QFont>
#include <QImage>
#include <QPainter>
#include <QPdfWriter>
#include <QTemporaryDir>
#include <QtTest>

class PlasmaWorkflow : public QObject {
    Q_OBJECT
private slots:
    void aboutDialogText();
    void openEditAndGenerate();
    void dropInvoiceOnPreviewAndField();
    void dropExtensionlessPdf();
    void dropExtensionlessImage();
    void dragMoveDoesNotRereadFile();
    void busyDropNeverReportsUnsupported();
    void dropUnsupportedFileShowsNotice();
    void dropUnreachableFileShowsNotice();
    void openExtensionlessPdfViaDialog();
    void openExtensionlessPngViaDialog();
    void openUnsupportedFileViaDialog();
    void openUnreachableFileViaDialog();
};

void PlasmaWorkflow::dropInvoiceOnPreviewAndField()
{
    QTemporaryDir temp;
    QVERIFY(temp.isValid());
    auto makePdf = [&](const QString &name, const QString &amount) {
        const QString path = temp.filePath(name);
        QPdfWriter pdf(path);
        pdf.setResolution(72);
        QPainter painter(&pdf);
        painter.drawText(30, 42, "Empfänger: Beispiel GmbH");
        painter.drawText(30, 65, "IBAN: DE89 3704 0044 0532 0130 00");
        painter.drawText(30, 88, "Zahlbetrag: " + amount);
        painter.end();
        return path;
    };
    const auto first = makePdf("eins.pdf", "12,34");
    const auto second = makePdf("zwei.pdf", "56,78");
    Window window;
    window.show();
    auto *preview = window.findChild<QGraphicsView *>();
    auto *amount = window.findChild<QLineEdit *>("paymentField3");
    QVERIFY(preview && amount);
    auto dropFile = [](QWidget *target, const QString &path) {
        QMimeData mime;
        mime.setUrls({QUrl::fromLocalFile(path)});
        QDragEnterEvent enter(QPoint(5, 5), Qt::CopyAction, &mime, Qt::LeftButton, Qt::NoModifier);
        QApplication::sendEvent(target, &enter);
        if (!enter.isAccepted()) return false;
        QDropEvent drop(QPointF(5, 5), Qt::CopyAction, &mime, Qt::LeftButton, Qt::NoModifier);
        QApplication::sendEvent(target, &drop);
        return drop.isAccepted();
    };
    QVERIFY(dropFile(preview->viewport(), first));
    QTRY_COMPARE(amount->text(), QString("12,34"));
    QVERIFY(dropFile(amount, second));
    QTRY_COMPARE(amount->text(), QString("56,78"));
}

void PlasmaWorkflow::aboutDialogText()
{
    const QString text = aboutText();
    QVERIFY(text.contains(QStringLiteral(GIRO_VERSION)));
    QVERIFY(text.contains(QStringLiteral("Programmierung: mit Unterstützung von KI-Assistenten (OpenAI ChatGPT, Hermes Agent).")));
}

void PlasmaWorkflow::openEditAndGenerate()
{
    QTemporaryDir temp;
    QVERIFY(temp.isValid());
    QSettings::setDefaultFormat(QSettings::IniFormat);
    QSettings::setPath(QSettings::IniFormat, QSettings::UserScope, temp.path());
    QApplication::setOrganizationName("GiroCodeTest");
    QApplication::setApplicationName("PlasmaWorkflow");

    const QString path = temp.filePath("beispiel.pdf");
    {
        QPdfWriter pdf(path);
        pdf.setResolution(72);
        QPainter painter(&pdf);
        painter.drawText(30, 42, "Empfänger: Beispiel GmbH");
        painter.drawText(30, 65, "IBAN: DE89 3704 0044 0532 0130 00");
        painter.drawText(30, 88, "Zahlbetrag: 24,90");
        painter.drawText(30, 111, "Rechnungsnummer: TEST-17");
        QVERIFY(painter.end());
    }

    Window window;
    window.show();
    auto *help = window.findChild<QMenu *>("helpMenu");
    auto *instructions = window.findChild<QAction *>("helpInstructions");
    auto *report = window.findChild<QAction *>("reportProblem");
    auto *about = window.findChild<QAction *>("aboutProgram");
    auto *licenses = window.findChild<QAction *>("openSourceLicenses");
    QVERIFY(help && instructions && report && about && licenses);
    QVERIFY(help->actions().contains(instructions));
    QVERIFY(help->actions().contains(report));
    QVERIFY(help->actions().contains(about));
    QVERIFY(help->actions().contains(licenses));
    QCOMPARE(instructions->shortcut(), QKeySequence(QKeySequence::HelpContents));
    QMimeData mime;
    mime.setUrls({QUrl::fromLocalFile(path)});
    QDragEnterEvent drag(QPoint(40, 100), Qt::CopyAction, &mime, Qt::LeftButton, Qt::NoModifier);
    QApplication::sendEvent(&window, &drag);
    QVERIFY(drag.isAccepted());
    QDropEvent drop(QPointF(40, 100), Qt::CopyAction, &mime, Qt::LeftButton, Qt::NoModifier);
    QApplication::sendEvent(&window, &drop);
    QVERIFY(drop.isAccepted());

    auto *amount = window.findChild<QLineEdit *>("paymentField3");
    auto *purpose = window.findChild<QLineEdit *>("paymentField4");
    auto *iban = window.findChild<QLineEdit *>("paymentField1");
    auto *generate = window.findChild<QPushButton *>("generateCode");
    auto *qr = window.findChild<QLabel *>("giroCodeImage");
    QVERIFY(amount && iban && purpose && generate && qr);
    QTRY_COMPARE(amount->text(), QString("24,90"));
    QCOMPARE(iban->text(), QString("DE89 3704 0044 0532 0130 00"));
    QCOMPARE(displayIban("FR1420041010050500013M02606"), QString("FR14 2004 1010 0505 0001 3M02 606"));
    const auto codeFor = [](const QString &value) {
        const QJsonArray fields{QStringLiteral("Beispiel GmbH"), value, QString(),
                                QStringLiteral("24,90"), QStringLiteral("Rechnung TEST-17")};
        const QByteArray data = QJsonDocument(fields).toJson(QJsonDocument::Compact);
        return takeBytes(giro_code(data.data(), data.size()));
    };
    const QByteArray grouped = codeFor(iban->text());
    QVERIFY(!QImage::fromData(grouped).isNull());
    QCOMPARE(grouped, codeFor("DE89370400440532013000"));
    amount->setFocus();
    QTest::keyClick(amount, Qt::Key_Tab);
    QCOMPARE(QApplication::focusWidget(), purpose);
    QTest::mouseClick(generate, Qt::LeftButton);
    QVERIFY(qr->isVisible());
    QVERIFY(!qr->pixmap().isNull());
    QTest::keyClick(amount, Qt::Key_End);
    QTest::keyClick(amount, Qt::Key_Backspace);
    QTest::keyClicks(amount, "5");
    QCOMPARE(amount->text(), QString("24,95"));
    QVERIFY(qr->isHidden());

    auto *preview = window.findChild<QGraphicsView *>();
    QVERIFY(preview && !preview->sceneRect().isEmpty());
    const QRectF rect = preview->sceneRect();
    const auto from = preview->mapFromScene(rect.width() * 0.05, rect.height() * 0.04);
    const auto to = preview->mapFromScene(rect.width() * 0.62, rect.height() * 0.08);
    QTest::mousePress(preview->viewport(), Qt::LeftButton, Qt::NoModifier, from);
    QTest::mouseMove(preview->viewport(), to);
    QTest::mouseRelease(preview->viewport(), Qt::LeftButton, Qt::NoModifier, to);
    QTest::keyClick(preview, Qt::Key_C, Qt::ControlModifier);
    QVERIFY(QApplication::clipboard()->text().contains("Beispiel GmbH"));
}

void PlasmaWorkflow::dropExtensionlessPdf()
{
    QTemporaryDir temp;
    QVERIFY(temp.isValid());
    const QString path = temp.filePath("rechnung");
    {
        QPdfWriter pdf(path);
        pdf.setResolution(72);
        QPainter painter(&pdf);
        painter.drawText(30, 42, "Empfänger: Beispiel GmbH");
        painter.drawText(30, 65, "IBAN: DE89 3704 0044 0532 0130 00");
        painter.drawText(30, 88, "Zahlbetrag: 99,99");
        QVERIFY(painter.end());
    }
    Window window;
    window.show();
    auto *preview = window.findChild<QGraphicsView *>();
    auto *amount = window.findChild<QLineEdit *>("paymentField3");
    QVERIFY(preview && amount);
    auto dropFile = [](QWidget *target, const QString &path) {
        QMimeData mime;
        mime.setUrls({QUrl::fromLocalFile(path)});
        QDragEnterEvent enter(QPoint(5, 5), Qt::CopyAction, &mime, Qt::LeftButton, Qt::NoModifier);
        QApplication::sendEvent(target, &enter);
        if (!enter.isAccepted()) return false;
        QDropEvent drop(QPointF(5, 5), Qt::CopyAction, &mime, Qt::LeftButton, Qt::NoModifier);
        QApplication::sendEvent(target, &drop);
        return drop.isAccepted();
    };
    QVERIFY(dropFile(preview->viewport(), path));
    QTRY_COMPARE(amount->text(), QString("99,99"));
}

void PlasmaWorkflow::dropExtensionlessImage()
{
    QTemporaryDir temp;
    QVERIFY(temp.isValid());
    // Wie ein Mail-Client: PNG ohne Dateiendung in /tmp.
    const QString path = temp.filePath("bild");
    QVERIFY(QFileInfo(path).suffix().isEmpty());
    QImage image(1000, 300, QImage::Format_RGB32);
    image.fill(Qt::white);
    {
        QPainter painter(&image);
        painter.setPen(Qt::black);
        painter.setFont(QFont(QStringLiteral("DejaVu Sans"), 34));
        painter.drawText(30, 70, QStringLiteral("Empfänger: Beispiel GmbH"));
        painter.drawText(30, 140, QStringLiteral("IBAN: DE89 3704 0044 0532 0130 00"));
        painter.drawText(30, 210, QStringLiteral("Zahlbetrag: 77,77"));
    }
    QVERIFY(image.save(path, "PNG"));
    QVERIFY(supported(QUrl::fromLocalFile(path)));

    Window window;
    window.show();
    auto *preview = window.findChild<QGraphicsView *>();
    auto *amount = window.findChild<QLineEdit *>("paymentField3");
    auto *notice = window.findChild<QLabel *>("noticeLabel");
    QVERIFY(preview && amount && notice);

    QMimeData mime;
    mime.setUrls({QUrl::fromLocalFile(path)});
    QDragEnterEvent enter(QPoint(5, 5), Qt::CopyAction, &mime, Qt::LeftButton, Qt::NoModifier);
    QApplication::sendEvent(preview->viewport(), &enter);
    QVERIFY(enter.isAccepted());
    QDropEvent drop(QPointF(5, 5), Qt::CopyAction, &mime, Qt::LeftButton, Qt::NoModifier);
    QApplication::sendEvent(preview->viewport(), &drop);
    QVERIFY(drop.isAccepted());
    QTRY_COMPARE(amount->text(), QString("77,77"));
    QVERIFY(notice->text() != unsupportedDropMessage());
}

void PlasmaWorkflow::dragMoveDoesNotRereadFile()
{
    QTemporaryDir temp;
    QVERIFY(temp.isValid());
    const QString path = temp.filePath("rechnung");
    {
        QPdfWriter pdf(path);
        pdf.setResolution(72);
        QPainter painter(&pdf);
        painter.drawText(30, 42, QStringLiteral("Empfänger: Beispiel GmbH"));
        QVERIFY(painter.end());
    }

    Window window;
    window.show();
    auto *preview = window.findChild<QGraphicsView *>();
    QVERIFY(preview);
    contentChecks = 0;

    QMimeData mime;
    mime.setUrls({QUrl::fromLocalFile(path)});
    QDragEnterEvent enter(QPoint(5, 5), Qt::CopyAction, &mime, Qt::LeftButton, Qt::NoModifier);
    QApplication::sendEvent(preview->viewport(), &enter);
    QVERIFY(enter.isAccepted());
    QCOMPARE(contentChecks, 1);

    // DragMove kommt während einer Ziehbewegung mehrfach: kein weiteres Lesen.
    for (int move = 2; move <= 5; ++move) {
        QDragMoveEvent dragMove(QPoint(move, move), Qt::CopyAction, &mime, Qt::LeftButton, Qt::NoModifier);
        QApplication::sendEvent(preview->viewport(), &dragMove);
        QVERIFY(dragMove.isAccepted());
        QCOMPARE(contentChecks, 1);
    }

    // Ein neuer Zug (DragLeave plus DragEnter) prüft den Inhalt wieder.
    QDragLeaveEvent leave;
    QApplication::sendEvent(preview->viewport(), &leave);
    QDragEnterEvent again(QPoint(5, 5), Qt::CopyAction, &mime, Qt::LeftButton, Qt::NoModifier);
    QApplication::sendEvent(preview->viewport(), &again);
    QVERIFY(again.isAccepted());
    QCOMPARE(contentChecks, 2);
}

void PlasmaWorkflow::busyDropNeverReportsUnsupported()
{
    // Regel direkt geprüft: unterstützt und beschäftigt darf nie die
    // Meldung "wird nicht unterstützt" erzeugen.
    QCOMPARE(decideDrop(true, false).action, DropAction::Accept);
    QVERIFY(decideDrop(true, false).message.isEmpty());
    QCOMPARE(decideDrop(true, true).action, DropAction::Busy);
    QCOMPARE(decideDrop(true, true).message, busyDropMessage());
    QVERIFY(decideDrop(true, true).message != unsupportedDropMessage());
    QCOMPARE(decideDrop(false, true).action, DropAction::Reject);
    QCOMPARE(decideDrop(false, true).message, unsupportedDropMessage());

    // Und in der laufenden Anwendung: bei aktivem Ladevorgang ein zweites
    // unterstütztes Element aufziehen, die Meldung bleibt eine Beschäftigt-Meldung.
    QTemporaryDir temp;
    QVERIFY(temp.isValid());
    const QString first = temp.filePath("gross");
    QImage big(3000, 2200, QImage::Format_RGB32);
    big.fill(Qt::white);
    {
        QPainter painter(&big);
        painter.setPen(Qt::black);
        painter.setFont(QFont(QStringLiteral("DejaVu Sans"), 60));
        painter.drawText(60, 160, QStringLiteral("Empfänger: Beispiel GmbH"));
        painter.drawText(60, 320, QStringLiteral("IBAN: DE89 3704 0044 0532 0130 00"));
        painter.drawText(60, 480, QStringLiteral("Zahlbetrag: 11,11"));
        for (int line = 0; line < 40; ++line)
            painter.drawText(60, 640 + line * 38, QStringLiteral("Rechnungsposition Nummer %1").arg(line));
    }
    QVERIFY(big.save(first, "PNG"));

    Window window;
    window.show();
    auto *notice = window.findChild<QLabel *>("noticeLabel");
    auto *preview = window.findChild<QGraphicsView *>();
    QVERIFY(notice && preview);
    window.openFile(first);

    QMimeData mime;
    mime.setUrls({QUrl::fromLocalFile(first)});
    QDragEnterEvent enter(QPoint(5, 5), Qt::CopyAction, &mime, Qt::LeftButton, Qt::NoModifier);
    QApplication::sendEvent(preview->viewport(), &enter);
    QVERIFY(notice->text() != unsupportedDropMessage());
    if (!enter.isAccepted())
        QCOMPARE(notice->text(), busyDropMessage());
    QTRY_VERIFY(notice->text() != tr("Rechnung wird gelesen …"));
    QVERIFY(notice->text() != unsupportedDropMessage());
}

void PlasmaWorkflow::dropUnsupportedFileShowsNotice()
{
    QTemporaryDir temp;
    QVERIFY(temp.isValid());
    const QString txtPath = temp.filePath("notiz.txt");
    QFile txt(txtPath);
    QVERIFY(txt.open(QIODevice::WriteOnly));
    txt.write("Nur ein Text.");
    txt.close();

    Window window;
    window.show();
    auto *notice = window.findChild<QLabel *>("noticeLabel");
    QVERIFY(notice);

    QMimeData mime;
    mime.setUrls({QUrl::fromLocalFile(txtPath)});
    QDragEnterEvent enter(QPoint(5, 5), Qt::CopyAction, &mime, Qt::LeftButton, Qt::NoModifier);
    QApplication::sendEvent(&window, &enter);
    QVERIFY(!enter.isAccepted());
    QCOMPARE(notice->text(), unsupportedDropMessage());
    QVERIFY(notice->text().contains(QStringLiteral("nicht unterstützt")));
}

void PlasmaWorkflow::dropUnreachableFileShowsNotice()
{
    QTemporaryDir temp;
    QVERIFY(temp.isValid());
    const QString pdfPath = temp.filePath("locked.pdf");
    {
        QPdfWriter pdf(pdfPath);
        pdf.setResolution(72);
        QPainter painter(&pdf);
        painter.drawText(30, 42, "Empfänger: Beispiel GmbH");
        painter.drawText(30, 65, "IBAN: DE89 3704 0044 0532 0130 00");
        painter.drawText(30, 88, "Zahlbetrag: 99,99");
        QVERIFY(painter.end());
    }
    QFile pdfFile(pdfPath);
    QVERIFY(pdfFile.setPermissions(QFile::WriteOwner));

    Window window;
    window.show();
    auto *preview = window.findChild<QGraphicsView *>();
    auto *notice = window.findChild<QLabel *>("noticeLabel");
    QVERIFY(preview && notice);

    QMimeData mime;
    mime.setUrls({QUrl::fromLocalFile(pdfPath)});
    QDragEnterEvent enter(QPoint(5, 5), Qt::CopyAction, &mime, Qt::LeftButton, Qt::NoModifier);
    QApplication::sendEvent(preview->viewport(), &enter);
    QVERIFY(!enter.isAccepted());
    QCOMPARE(notice->text(), unreachableFileMessage());
    QVERIFY(notice->text().contains(tr("Die Datei ist für die App nicht erreichbar.")));
}

static QString g_dialogFilter;
static QString g_dialogPath;

static QString dialogHook(QWidget *, const QString &, const QString &, const QString &filter)
{
    g_dialogFilter = filter;
    return g_dialogPath;
}

void PlasmaWorkflow::openExtensionlessPdfViaDialog()
{
    QTemporaryDir temp;
    QVERIFY(temp.isValid());
    const QString path = temp.filePath("rechnung");
    {
        QPdfWriter pdf(path);
        pdf.setResolution(72);
        QPainter painter(&pdf);
        painter.drawText(30, 42, "Empfänger: Beispiel GmbH");
        painter.drawText(30, 65, "IBAN: DE89 3704 0044 0532 0130 00");
        painter.drawText(30, 88, "Zahlbetrag: 88,88");
        QVERIFY(painter.end());
    }

    Window window;
    window.show();
    auto *amount = window.findChild<QLineEdit *>("paymentField3");
    QVERIFY(amount);

    g_dialogPath = path;
    g_dialogFilter.clear();
    testOpenFileDialogHook = dialogHook;
    window.openDialog();
    testOpenFileDialogHook = nullptr;

    QVERIFY(g_dialogFilter.contains(tr("Alle Dateien (*)")));
    QTRY_COMPARE(amount->text(), QString("88,88"));
}

void PlasmaWorkflow::openExtensionlessPngViaDialog()
{
    QTemporaryDir temp;
    QVERIFY(temp.isValid());
    const QString path = temp.filePath("bild");
    QVERIFY(QFileInfo(path).suffix().isEmpty());
    QImage image(1000, 300, QImage::Format_RGB32);
    image.fill(Qt::white);
    {
        QPainter painter(&image);
        painter.setPen(Qt::black);
        painter.setFont(QFont(QStringLiteral("DejaVu Sans"), 34));
        painter.drawText(30, 70, QStringLiteral("Empfänger: Beispiel GmbH"));
        painter.drawText(30, 140, QStringLiteral("IBAN: DE89 3704 0044 0532 0130 00"));
        painter.drawText(30, 210, QStringLiteral("Zahlbetrag: 66,66"));
    }
    QVERIFY(image.save(path, "PNG"));

    Window window;
    window.show();
    auto *amount = window.findChild<QLineEdit *>("paymentField3");
    QVERIFY(amount);

    g_dialogPath = path;
    g_dialogFilter.clear();
    testOpenFileDialogHook = dialogHook;
    window.openDialog();
    testOpenFileDialogHook = nullptr;

    QVERIFY(g_dialogFilter.contains(tr("Alle Dateien (*)")));
    QTRY_COMPARE(amount->text(), QString("66,66"));
}

void PlasmaWorkflow::openUnsupportedFileViaDialog()
{
    QTemporaryDir temp;
    QVERIFY(temp.isValid());
    const QString txtPath = temp.filePath("notiz.txt");
    QFile txt(txtPath);
    QVERIFY(txt.open(QIODevice::WriteOnly));
    txt.write("Nur ein Text.");
    txt.close();

    Window window;
    window.show();
    auto *notice = window.findChild<QLabel *>("noticeLabel");
    QVERIFY(notice);

    g_dialogPath = txtPath;
    g_dialogFilter.clear();
    testOpenFileDialogHook = dialogHook;
    window.openDialog();
    testOpenFileDialogHook = nullptr;

    QCOMPARE(notice->text(), unsupportedDropMessage());
    QVERIFY(notice->text().contains(tr("nicht unterstützt")));
}

void PlasmaWorkflow::openUnreachableFileViaDialog()
{
    QTemporaryDir temp;
    QVERIFY(temp.isValid());
    const QString missingPath = temp.filePath("nicht-vorhanden.pdf");

    Window window;
    window.show();
    auto *notice = window.findChild<QLabel *>("noticeLabel");
    QVERIFY(notice);

    g_dialogPath = missingPath;
    g_dialogFilter.clear();
    testOpenFileDialogHook = dialogHook;
    window.openDialog();
    testOpenFileDialogHook = nullptr;

    QCOMPARE(notice->text(), unreachableFileMessage());
    QVERIFY(notice->text().contains(tr("Die Datei ist für die App nicht erreichbar.")));
}

QTEST_MAIN(PlasmaWorkflow)
#include "ui_test.moc"
