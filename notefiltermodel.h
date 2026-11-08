#pragma once

#include <QSortFilterProxyModel>
#include <QtQml/qqmlregistration.h>

// The notes of a NotesModel shown in the note list. Normally that's all of
// them, in the same order and rows. While isolatedId is set, it's only that
// note, or none if it has been deleted, so other notes' titles can't be seen,
// e.g. while sharing the screen.
class NoteFilterModel : public QSortFilterProxyModel
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(QString isolatedId READ isolatedId WRITE setIsolatedId NOTIFY isolatedIdChanged)

public:
    explicit NoteFilterModel(QObject *parent = nullptr);

    QString isolatedId() const;
    void setIsolatedId(const QString &id);

signals:
    void isolatedIdChanged();

protected:
    bool filterAcceptsRow(int sourceRow, const QModelIndex &sourceParent) const override;

private:
    QString m_isolatedId;
};
