#pragma once

#include <QPointer>
#include <QQuickTextDocument>
#include <QSyntaxHighlighter>
#include <QTextCharFormat>
#include <QtQml/qqmlregistration.h>

// Highlights every occurrence of searchText in a TextEdit's document,
// ignoring case. The highlights are only drawn: QSyntaxHighlighter sets them
// on the text's layout rather than in the document, so they aren't part of the
// document's formatting and never reach its Markdown, the undo history or a
// copy of the document.
class SearchHighlighter : public QSyntaxHighlighter
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(QQuickTextDocument *document READ quickDocument WRITE setQuickDocument NOTIFY documentChanged)
    Q_PROPERTY(QString searchText READ searchText WRITE setSearchText NOTIFY searchTextChanged)

public:
    explicit SearchHighlighter(QObject *parent = nullptr);

    QQuickTextDocument *quickDocument() const;
    void setQuickDocument(QQuickTextDocument *document);

    QString searchText() const;
    void setSearchText(const QString &text);

    // The position in the document of the first occurrence of searchText, or
    // -1 if there isn't one.
    Q_INVOKABLE int firstMatch() const;

signals:
    void documentChanged();
    void searchTextChanged();

protected:
    void highlightBlock(const QString &text) override;

private:
    QPointer<QQuickTextDocument> m_quickDocument;
    QString m_searchText;
    QTextCharFormat m_format;
};
