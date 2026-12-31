package com.polyforms.vinarium.shared.components.styles

import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.ArrowForward
import androidx.compose.material.icons.automirrored.rounded.HelpOutline
import androidx.compose.material.icons.automirrored.rounded.Logout
import androidx.compose.material.icons.automirrored.rounded.NoteAdd
import androidx.compose.material.icons.rounded.Link
import androidx.compose.material.icons.rounded.ArrowDownward
import androidx.compose.material.icons.rounded.UnfoldMore
import androidx.compose.material.icons.rounded.Schedule
import androidx.compose.material.icons.outlined.AccountCircle
import androidx.compose.material.icons.outlined.ArrowCircleUp
import androidx.compose.material.icons.outlined.Business
import androidx.compose.material.icons.outlined.CameraAlt
import androidx.compose.material.icons.outlined.CardGiftcard
import androidx.compose.material.icons.outlined.CheckCircle
import androidx.compose.material.icons.outlined.Coffee
import androidx.compose.material.icons.outlined.Comment
import androidx.compose.material.icons.outlined.Draw
import androidx.compose.material.icons.outlined.Eco
import androidx.compose.material.icons.outlined.Edit
import androidx.compose.material.icons.outlined.Email
import androidx.compose.material.icons.outlined.EmojiEvents
import androidx.compose.material.icons.outlined.Euro
import androidx.compose.material.icons.outlined.GridView
import androidx.compose.material.icons.outlined.Group
import androidx.compose.material.icons.outlined.Image
import androidx.compose.material.icons.outlined.Inbox
import androidx.compose.material.icons.outlined.Kitchen
import androidx.compose.material.icons.outlined.Layers
import androidx.compose.material.icons.outlined.LocationOff
import androidx.compose.material.icons.outlined.Lightbulb
import androidx.compose.material.icons.outlined.LocalFireDepartment
import androidx.compose.material.icons.outlined.Map
import androidx.compose.material.icons.outlined.MoveToInbox
import androidx.compose.material.icons.outlined.Outbox
import androidx.compose.material.icons.outlined.Palette
import androidx.compose.material.icons.outlined.Person
import androidx.compose.material.icons.outlined.PersonAdd
import androidx.compose.material.icons.outlined.PhotoLibrary
import androidx.compose.material.icons.outlined.Place
import androidx.compose.material.icons.outlined.Sell
import androidx.compose.material.icons.outlined.ShoppingBag
import androidx.compose.material.icons.outlined.ShoppingCart
import androidx.compose.material.icons.outlined.SportsBar
import androidx.compose.material.icons.outlined.Verified
import androidx.compose.material.icons.outlined.WaterDrop
import androidx.compose.material.icons.rounded.AccountCircle
import androidx.compose.material.icons.rounded.Add
import androidx.compose.material.icons.rounded.AddCircle
import androidx.compose.material.icons.rounded.AddCircleOutline
import androidx.compose.material.icons.rounded.AllInclusive
import androidx.compose.material.icons.rounded.ArrowCircleDown
import androidx.compose.material.icons.rounded.ArrowCircleRight
import androidx.compose.material.icons.rounded.ArrowCircleUp
import androidx.compose.material.icons.rounded.ArrowOutward
import androidx.compose.material.icons.rounded.ArrowUpward
import androidx.compose.material.icons.rounded.AttachFile
import androidx.compose.material.icons.rounded.AutoAwesome
import androidx.compose.material.icons.rounded.Badge
import androidx.compose.material.icons.rounded.Bookmark
import androidx.compose.material.icons.rounded.CalendarToday
import androidx.compose.material.icons.rounded.Cancel
import androidx.compose.material.icons.rounded.CameraAlt
import androidx.compose.material.icons.rounded.CenterFocusStrong
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material.icons.rounded.CheckCircle
import androidx.compose.material.icons.rounded.ChevronLeft
import androidx.compose.material.icons.rounded.ChevronRight
import androidx.compose.material.icons.rounded.Circle
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.ContentCopy
import androidx.compose.material.icons.rounded.CropFree
import androidx.compose.material.icons.rounded.DeleteOutline
import androidx.compose.material.icons.rounded.Description
import androidx.compose.material.icons.rounded.DocumentScanner
import androidx.compose.material.icons.rounded.EditCalendar
import androidx.compose.material.icons.rounded.Email
import androidx.compose.material.icons.rounded.ExpandMore
import androidx.compose.material.icons.rounded.Favorite
import androidx.compose.material.icons.rounded.FavoriteBorder
import androidx.compose.material.icons.rounded.FileDownload
import androidx.compose.material.icons.rounded.FileUpload
import androidx.compose.material.icons.rounded.FilterList
import androidx.compose.material.icons.rounded.FlashOff
import androidx.compose.material.icons.rounded.FlashOn
import androidx.compose.material.icons.rounded.FormatQuote
import androidx.compose.material.icons.rounded.GridOn
import androidx.compose.material.icons.rounded.Group
import androidx.compose.material.icons.rounded.History
import androidx.compose.material.icons.rounded.HourglassBottom
import androidx.compose.material.icons.rounded.HourglassTop
import androidx.compose.material.icons.rounded.InstallMobile
import androidx.compose.material.icons.rounded.Key
import androidx.compose.material.icons.rounded.Kitchen
import androidx.compose.material.icons.rounded.Layers
import androidx.compose.material.icons.rounded.Lock
import androidx.compose.material.icons.rounded.ManageSearch
import androidx.compose.material.icons.rounded.MoreHoriz
import androidx.compose.material.icons.rounded.NearMe
import androidx.compose.material.icons.rounded.OpenWith
import androidx.compose.material.icons.rounded.PanTool
import androidx.compose.material.icons.rounded.Person
import androidx.compose.material.icons.rounded.PhoneAndroid
import androidx.compose.material.icons.rounded.Public
import androidx.compose.material.icons.rounded.RadioButtonUnchecked
import androidx.compose.material.icons.rounded.Remove
import androidx.compose.material.icons.rounded.RemoveCircleOutline
import androidx.compose.material.icons.rounded.Search
import androidx.compose.material.icons.rounded.Settings
import androidx.compose.material.icons.rounded.Star
import androidx.compose.material.icons.rounded.StarBorder
import androidx.compose.material.icons.rounded.SwapHoriz
import androidx.compose.material.icons.rounded.TableRows
import androidx.compose.material.icons.rounded.TextFields
import androidx.compose.material.icons.rounded.Thermostat
import androidx.compose.material.icons.rounded.Tune
import androidx.compose.material.icons.rounded.ViewColumn
import androidx.compose.material.icons.rounded.WbSunny
import androidx.compose.material.icons.rounded.WifiOff
import androidx.compose.material.icons.rounded.WorkspacePremium
import androidx.compose.ui.graphics.vector.ImageVector

/** The iOS symbol names, in the closest Material drawing. The app's own are in `VinariumSymbols.kt`. */
private val symbols: Map<String, ImageVector> = mapOf(
    "applelogo" to Icons.Outlined.Eco,
    "arrow.down.app" to Icons.Rounded.InstallMobile,
    "arrow.down.circle.fill" to Icons.Rounded.ArrowCircleDown,
    "arrow.left.arrow.right" to Icons.Rounded.SwapHoriz,
    "arrow.right" to Icons.AutoMirrored.Rounded.ArrowForward,
    "arrow.right.circle.fill" to Icons.Rounded.ArrowCircleRight,
    "arrow.up" to Icons.Rounded.ArrowUpward,
    "arrow.up.and.down.and.arrow.left.and.right" to Icons.Rounded.OpenWith,
    "arrow.up.circle" to Icons.Outlined.ArrowCircleUp,
    "arrow.up.circle.fill" to Icons.Rounded.ArrowCircleUp,
    "arrow.up.right" to Icons.Rounded.ArrowOutward,
    "bag" to Icons.Outlined.ShoppingBag,
    "bolt.fill" to Icons.Rounded.FlashOn,
    "bolt.slash.fill" to Icons.Rounded.FlashOff,
    "bookmark.fill" to Icons.Rounded.Bookmark,
    "building.2" to Icons.Outlined.Business,
    "chevron.up.chevron.down" to Icons.Rounded.UnfoldMore,
    "arrow.down" to Icons.Rounded.ArrowDownward,
    "cabinet" to Icons.Outlined.Kitchen,
    "cabinet.fill" to Icons.Rounded.Kitchen,
    "calendar" to Icons.Rounded.CalendarToday,
    "calendar.badge.clock" to Icons.Rounded.EditCalendar,
    "camera" to Icons.Outlined.CameraAlt,
    "camera.fill" to Icons.Rounded.CameraAlt,
    "camera.viewfinder" to Icons.Rounded.CenterFocusStrong,
    "cart" to Icons.Outlined.ShoppingCart,
    "character.cursor.ibeam" to Icons.Rounded.TextFields,
    "checkmark" to Icons.Rounded.Check,
    "checkmark.circle" to Icons.Outlined.CheckCircle,
    "checkmark.circle.fill" to Icons.Rounded.CheckCircle,
    "chevron.down" to Icons.Rounded.ExpandMore,
    "chevron.forward" to Icons.Rounded.ChevronRight,
    "chevron.left" to Icons.Rounded.ChevronLeft,
    "chevron.right" to Icons.Rounded.ChevronRight,
    "circle" to Icons.Rounded.RadioButtonUnchecked,
    "circle.dashed" to Icons.Rounded.RadioButtonUnchecked,
    "circle.fill" to Icons.Rounded.Circle,
    "clock" to Icons.Rounded.Schedule,
    "clock.arrow.circlepath" to Icons.Rounded.History,
    "crown.fill" to Icons.Rounded.WorkspacePremium,
    "cup.and.saucer" to Icons.Outlined.Coffee,
    "doc.badge.plus" to Icons.AutoMirrored.Rounded.NoteAdd,
    "doc.on.doc" to Icons.Rounded.ContentCopy,
    "doc.text" to Icons.Rounded.Description,
    "doc.text.fill" to Icons.Rounded.Description,
    "drop" to Icons.Outlined.WaterDrop,
    "ellipsis" to Icons.Rounded.MoreHoriz,
    "envelope" to Icons.Outlined.Email,
    "envelope.fill" to Icons.Rounded.Email,
    "eurosign.circle" to Icons.Outlined.Euro,
    "flame" to Icons.Outlined.LocalFireDepartment,
    "gearshape" to Icons.Rounded.Settings,
    "gift" to Icons.Outlined.CardGiftcard,
    "globe.europe.africa" to Icons.Rounded.Public,
    "hand.raised.fill" to Icons.Rounded.PanTool,
    "heart" to Icons.Rounded.FavoriteBorder,
    "heart.fill" to Icons.Rounded.Favorite,
    "hourglass.bottomhalf.filled" to Icons.Rounded.HourglassBottom,
    "hourglass.tophalf.filled" to Icons.Rounded.HourglassTop,
    "infinity" to Icons.Rounded.AllInclusive,
    "iphone" to Icons.Rounded.PhoneAndroid,
    "key.fill" to Icons.Rounded.Key,
    "leaf" to Icons.Outlined.Eco,
    "lightbulb" to Icons.Outlined.Lightbulb,
    "line.3.horizontal.decrease" to Icons.Rounded.FilterList,
    "location.fill" to Icons.Rounded.NearMe,
    "lock.fill" to Icons.Rounded.Lock,
    "magnifyingglass" to Icons.Rounded.Search,
    "map" to Icons.Outlined.Map,
    "mappin" to Icons.Outlined.Place,
    "mappin.slash" to Icons.Outlined.LocationOff,
    "mug" to Icons.Outlined.SportsBar,
    "minus" to Icons.Rounded.Remove,
    "link" to Icons.Rounded.Link,
    "minus.circle" to Icons.Rounded.RemoveCircleOutline,
    "paintpalette" to Icons.Outlined.Palette,
    "paperclip" to Icons.Rounded.AttachFile,
    "pencil" to Icons.Outlined.Edit,
    "person" to Icons.Outlined.Person,
    "person.2" to Icons.Outlined.Group,
    "person.2.badge" to Icons.Outlined.Group,
    "person.2.fill" to Icons.Rounded.Group,
    "person.badge.plus" to Icons.Outlined.PersonAdd,
    "person.crop.circle" to Icons.Outlined.AccountCircle,
    "person.crop.circle.fill" to Icons.Rounded.AccountCircle,
    "person.fill" to Icons.Rounded.Person,
    "person.text.rectangle.fill" to Icons.Rounded.Badge,
    "photo" to Icons.Outlined.Image,
    "photo.on.rectangle" to Icons.Outlined.PhotoLibrary,
    "plus" to Icons.Rounded.Add,
    "plus.circle" to Icons.Rounded.AddCircleOutline,
    "plus.circle.fill" to Icons.Rounded.AddCircle,
    "questionmark.circle" to Icons.AutoMirrored.Rounded.HelpOutline,
    "rectangle.portrait.and.arrow.right" to Icons.AutoMirrored.Rounded.Logout,
    "rectangle.split.1x2" to Icons.Rounded.TableRows,
    "rectangle.split.3x1" to Icons.Rounded.ViewColumn,
    "rosette" to Icons.Outlined.EmojiEvents,
    "seal" to Icons.Outlined.Verified,
    "signature" to Icons.Outlined.Draw,
    "slider.horizontal.3" to Icons.Rounded.Tune,
    "sparkles" to Icons.Rounded.AutoAwesome,
    "square.and.arrow.down" to Icons.Rounded.FileDownload,
    "square.and.arrow.up" to Icons.Rounded.FileUpload,
    "square.and.arrow.up.fill" to Icons.Rounded.FileUpload,
    "square.grid.2x2" to Icons.Outlined.GridView,
    "square.grid.3x3" to Icons.Rounded.GridOn,
    "square.grid.3x3.fill" to Icons.Rounded.GridOn,
    "square.stack.3d.up" to Icons.Outlined.Layers,
    "square.stack.3d.up.fill" to Icons.Rounded.Layers,
    "star" to Icons.Rounded.StarBorder,
    "star.fill" to Icons.Rounded.Star,
    "sun.max.fill" to Icons.Rounded.WbSunny,
    "tag" to Icons.Outlined.Sell,
    "text.bubble" to Icons.Outlined.Comment,
    "text.magnifyingglass" to Icons.Rounded.ManageSearch,
    "text.quote" to Icons.Rounded.FormatQuote,
    "text.viewfinder" to Icons.Rounded.DocumentScanner,
    "thermometer.medium" to Icons.Rounded.Thermostat,
    "trash" to Icons.Rounded.DeleteOutline,
    "tray.and.arrow.down" to Icons.Outlined.MoveToInbox,
    "tray.and.arrow.up" to Icons.Outlined.Outbox,
    "tray.full" to Icons.Outlined.Inbox,
    "viewfinder" to Icons.Rounded.CropFree,
    "wifi.slash" to Icons.Rounded.WifiOff,
    "xmark" to Icons.Rounded.Close,
    "xmark.circle.fill" to Icons.Rounded.Cancel,
)

/** `Image(systemName:)`: a symbol by its iOS name. A name nobody mapped fails at once. */
@Suppress("FunctionName")
fun Symbol(name: String): ImageVector =
    vinariumSymbols[name] ?: symbols[name] ?: error("No Android drawing for the symbol $name")
