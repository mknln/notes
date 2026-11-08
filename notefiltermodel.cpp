#include "notefiltermodel.h"

#include "notesmodel.h"

NoteFilterModel::NoteFilterModel(QObject *parent)
    : QSortFilterProxyModel(parent)
{
}

QString NoteFilterModel::isolatedId() const
{
    return m_isolatedId;
}

void NoteFilterModel::setIsolatedId(const QString &id)
{
    if (id == m_isolatedId)
        return;
#if QT_VERSION >= QT_VERSION_CHECK(6, 10, 0)
    beginFilterChange();
    m_isolatedId = id;
    endFilterChange(Direction::Rows);
#else
    m_isolatedId = id;
    invalidateRowsFilter();
#endif
    emit isolatedIdChanged();
}

bool NoteFilterModel::filterAcceptsRow(int sourceRow, const QModelIndex &sourceParent) const
{
    if (m_isolatedId.isEmpty())
        return true;
    const QModelIndex index = sourceModel()->index(sourceRow, 0, sourceParent);
    return index.data(NotesModel::NoteIdRole).toString() == m_isolatedId;
}
