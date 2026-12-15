#pragma once

#include <QObject>
#include <QStringList>
#include <QVariantList>

class QQuickItem;
class QQuickWindow;

// Vimium-style link hints for the F key: collects every clickable control on
// screen, assigns home-row labels, and dispatches a click or focuses a field.
class LinkHints : public QObject {
    Q_OBJECT

public:
    using QObject::QObject;

    Q_INVOKABLE QStringList labels(int count) const;
    Q_INVOKABLE QVariantList targets(QQuickWindow *window) const;
    Q_INVOKABLE void click(QQuickItem *item) const;
};
