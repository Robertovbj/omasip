#include "linkhints.h"

#include <QCoreApplication>
#include <QMouseEvent>
#include <QQuickItem>
#include <QQuickWindow>

namespace {

// Vimium home-row alphabet for comfortable one- or two-key hints.
const QString alphabet = QStringLiteral("sadfjklewcmpgh");

bool editable(const QObject *item) {
    return (item->inherits("QQuickTextInput") || item->inherits("QQuickTextEdit"))
           && !item->property("readOnly").toBool();
}

bool takesLeftClick(const QObject *object) {
    return object->property("acceptedButtons").value<Qt::MouseButtons>() & Qt::LeftButton;
}

bool clickable(const QQuickItem *item) {
    if (item->inherits("QQuickAbstractButton") || editable(item))
        return true;
    if (item->inherits("QQuickMouseArea"))
        return takesLeftClick(item)
               && item->property("cursorShape").value<Qt::CursorShape>() == Qt::PointingHandCursor;
    for (const QObject *child : item->children()) {
        if (child->inherits("QQuickTapHandler") && child->property("enabled").toBool() && takesLeftClick(child))
            return true;
    }
    return false;
}

void collect(QQuickItem *item, QQuickItem *root, QRectF clip, QVariantList &found, bool skipOverlay) {
    if (!item->isVisible() || !item->isEnabled() || item->opacity() <= 0
        || (skipOverlay && item->inherits("QQuickOverlay"))
        || item->objectName() == QLatin1String("hintLayer"))
        return;

    const QRectF rect = item->mapRectToItem(root, QRectF(0, 0, item->width(), item->height()));
    if (!rect.isEmpty() && clip.contains(rect.center()) && clickable(item)) {
        const QPointF at = (rect & clip).topLeft();
        found.append(QVariantMap{{QStringLiteral("item"), QVariant::fromValue<QObject *>(item)},
                                 {QStringLiteral("x"), at.x()},
                                 {QStringLiteral("y"), at.y()}});
    }
    if (item->clip())
        clip &= rect;
    const QList<QQuickItem *> children = item->childItems();
    for (QQuickItem *child : children)
        collect(child, root, clip, found, skipOverlay);
}

// Finds the topmost visible popup content item inside QQuickOverlay (if any),
// so Vimium hints target the active modal rather than dimmed controls behind it.
QQuickItem *topmostPopupRoot(QQuickItem *root) {
    for (QQuickItem *child : root->childItems()) {
        if (!child->inherits("QQuickOverlay") || !child->isVisible())
            continue;
        const QList<QQuickItem *> overlayChildren = child->childItems();
        for (qsizetype i = overlayChildren.size() - 1; i >= 0; --i) {
            QQuickItem *popupItem = overlayChildren[i];
            if (!popupItem->isVisible() || popupItem->opacity() <= 0
                || popupItem->objectName() == QLatin1String("hintLayer"))
                continue;
            // Skip plain modal scrim rectangles (they have no child items).
            if (popupItem->childItems().isEmpty())
                continue;
            return popupItem;
        }
    }
    return nullptr;
}

} // namespace

QStringList LinkHints::labels(int count) const {
    int length = 1;
    for (int fits = alphabet.size(); fits < count; fits *= alphabet.size())
        ++length;
    QStringList result;
    for (int i = 0; i < count; ++i) {
        QString label;
        for (int n = i, place = 0; place < length; ++place, n /= alphabet.size())
            label.prepend(alphabet.at(n % alphabet.size()));
        result.append(label);
    }
    return result;
}

QVariantList LinkHints::targets(QQuickWindow *window) const {
    QVariantList found;
    if (!window)
        return found;
    QQuickItem *root = window->contentItem();
    const QRectF bounds(QPointF(0, 0), window->size());
    if (QQuickItem *popup = topmostPopupRoot(root)) {
        collect(popup, root, bounds, found, false);
        if (!found.isEmpty())
            return found;
    }
    collect(root, root, bounds, found, true);
    return found;
}

void LinkHints::click(QQuickItem *item) const {
    if (!item || !item->window())
        return;
    if (editable(item)) {
        item->forceActiveFocus(Qt::ShortcutFocusReason);
        return;
    }
    QQuickWindow *window = item->window();
    const QPointF at = item->mapToScene(QPointF(item->width() / 2, item->height() / 2));
    const QPointF global = window->mapToGlobal(at);
    QMouseEvent press(QEvent::MouseButtonPress, at, at, global, Qt::LeftButton, Qt::LeftButton, Qt::NoModifier);
    QCoreApplication::sendEvent(window, &press);
    QMouseEvent release(QEvent::MouseButtonRelease, at, at, global, Qt::LeftButton, Qt::NoButton, Qt::NoModifier);
    QCoreApplication::sendEvent(window, &release);
}
