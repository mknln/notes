#include "searchhighlighter.h"

#include <QTextBlock>
#include <QTextDocument>

SearchHighlighter::SearchHighlighter(QObject *parent)
    : QSyntaxHighlighter(parent)
{
    // The usual yellow of found text, with dark text so it's readable in dark
    // themes too.
    m_format.setBackground(QColor(0xff, 0xe0, 0x40));
    m_format.setForeground(Qt::black);
}

QQuickTextDocument *SearchHighlighter::quickDocument() const
{
    return m_quickDocument;
}

void SearchHighlighter::setQuickDocument(QQuickTextDocument *document)
{
    if (document == m_quickDocument)
        return;
    m_quickDocument = document;
    setDocument(document ? document->textDocument() : nullptr);
    emit documentChanged();
}

QString SearchHighlighter::searchText() const
{
    return m_searchText;
}

void SearchHighlighter::setSearchText(const QString &text)
{
    if (text == m_searchText)
        return;
    m_searchText = text;
    rehighlight();
    emit searchTextChanged();
}

int SearchHighlighter::firstMatch() const
{
    const QTextDocument *doc = document();
    if (!doc || m_searchText.isEmpty())
        return -1;
    for (QTextBlock block = doc->begin(); block.isValid(); block = block.next()) {
        const qsizetype index = block.text().indexOf(m_searchText, 0, Qt::CaseInsensitive);
        if (index >= 0)
            return block.position() + int(index);
    }
    return -1;
}

void SearchHighlighter::highlightBlock(const QString &text)
{
    if (m_searchText.isEmpty())
        return;
    for (qsizetype i = text.indexOf(m_searchText, 0, Qt::CaseInsensitive); i >= 0;
         i = text.indexOf(m_searchText, i + m_searchText.size(), Qt::CaseInsensitive))
        setFormat(int(i), int(m_searchText.size()), m_format);
}
