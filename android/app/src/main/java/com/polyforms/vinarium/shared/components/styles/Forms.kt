package com.polyforms.vinarium.shared.components.styles

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.wrapContentSize
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.Button
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.Switch
import androidx.compose.material3.SwitchDefaults
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardCapitalization
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.shared.L

/** A section of an inset grouped form: a small caps header, white rows, a footer. */
@Composable
fun FormSection(
    header: String? = null,
    footer: String? = null,
    modifier: Modifier = Modifier,
    /** The footer says what went wrong: in red. */
    footerIsError: Boolean = false,
    content: @Composable ColumnScope.() -> Unit,
) {
    val colors = Vinarium.colors
    Column(modifier.fillMaxWidth().padding(horizontal = 16.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
        if (header != null) {
            Text(header, style = Vinarium.type.footnote, color = colors.secondaryLabel, modifier = Modifier.padding(horizontal = 16.dp).semantics { heading() })
        }
        Column(Modifier.fillMaxWidth().clip(RoundedCornerShape(26.dp)).background(colors.secondaryGroupedBackground), content = content)
        if (footer != null) {
            Text(footer, style = Vinarium.type.footnote, color = if (footerIsError) colors.red else colors.secondaryLabel, modifier = Modifier.padding(horizontal = 16.dp))
        }
    }
}

/** A row of a form section, with its hairline below unless it is the last. */
@Composable
fun FormRow(modifier: Modifier = Modifier, divider: Boolean = true, onClick: (() -> Unit)? = null, content: @Composable RowScope.() -> Unit) {
    Column {
        Row(
            modifier
                .fillMaxWidth()
                .heightIn(min = 52.dp)
                .then(if (onClick != null) Modifier.clickable(onClick = onClick) else Modifier)
                .padding(horizontal = 16.dp, vertical = 10.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(12.dp),
            content = content,
        )
        if (divider) VinariumDivider(Modifier.padding(start = 16.dp))
    }
}

/** What a row that opens a page ends with. */
@Composable
fun Chevron() = Icon(Symbol("chevron.forward"), null, Modifier.size(20.dp), tint = Vinarium.colors.tertiaryLabel)

/** A `Button` in a form: its symbol and its title in the accent, or in red when it destroys. */
@Composable
fun ActionRow(
    title: String,
    symbol: String?,
    enabled: Boolean = true,
    destructive: Boolean = false,
    centered: Boolean = false,
    isBusy: Boolean = false,
    divider: Boolean = false,
    onClick: () -> Unit,
) {
    val colors = Vinarium.colors
    val tint = (if (destructive) colors.red else colors.accent).copy(alpha = if (enabled) 1f else 0.4f)
    Column {
        Row(
            Modifier.fillMaxWidth().heightIn(min = 52.dp)
                .clickable(enabled && !isBusy, role = Role.Button, onClick = onClick)
                .then(if (isBusy) Modifier.semantics { contentDescription = title } else Modifier)
                .padding(horizontal = 16.dp, vertical = 10.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(12.dp, if (centered) Alignment.CenterHorizontally else Alignment.Start),
        ) {
            if (isBusy) {
                CircularProgressIndicator(Modifier.size(20.dp), color = colors.secondaryLabel, strokeWidth = 2.dp)
            } else {
                if (symbol != null) Icon(Symbol(symbol), null, Modifier.size(22.dp), tint = tint)
                Text(title, style = Vinarium.type.body, color = tint)
            }
        }
        if (divider) VinariumDivider(Modifier.padding(start = 16.dp))
    }
}

/** A bare text field with a grey placeholder, as SwiftUI draws one inside a form row. */
@Composable
fun PlainTextField(
    value: String,
    onValueChange: (String) -> Unit,
    placeholder: String,
    modifier: Modifier = Modifier,
    style: TextStyle = Vinarium.type.body,
    keyboardType: KeyboardType = KeyboardType.Text,
    capitalization: KeyboardCapitalization = KeyboardCapitalization.Sentences,
    singleLine: Boolean = true,
    minLines: Int = 1,
    maxLines: Int = if (singleLine) 1 else 6,
    textAlign: TextAlign = TextAlign.Start,
    focusRequester: FocusRequester? = null,
    /** What the keyboard's own key says, once it has something to do. */
    imeAction: ImeAction = ImeAction.Done,
    onDone: (() -> Unit)? = null,
    decoration: @Composable (field: @Composable () -> Unit) -> Unit = { it() },
) {
    val colors = Vinarium.colors
    BasicTextField(
        value,
        onValueChange,
        modifier.then(if (focusRequester != null) Modifier.focusRequester(focusRequester) else Modifier),
        textStyle = style.copy(color = colors.label, textAlign = textAlign),
        cursorBrush = SolidColor(colors.accent),
        singleLine = singleLine,
        minLines = minLines,
        maxLines = maxLines,
        keyboardOptions = KeyboardOptions(
            capitalization = capitalization,
            keyboardType = keyboardType,
            imeAction = if (onDone == null) ImeAction.Default else imeAction,
        ),
        keyboardActions = if (onDone == null) KeyboardActions.Default else KeyboardActions { onDone() },
        decorationBox = { field ->
            decoration {
                // The field takes the whole width, or its text would not reach the trailing edge.
                Box(Modifier.fillMaxWidth(), propagateMinConstraints = true) {
                    if (value.isEmpty()) {
                        Text(
                            placeholder,
                            Modifier.fillMaxWidth(),
                            style = style.copy(textAlign = textAlign),
                            color = colors.tertiaryLabel,
                        )
                    }
                    field()
                }
            }
        },
    )
}

/** A text field that is a whole row of a form: its margins take the tap too. */
@Composable
fun FieldRow(
    value: String,
    onValueChange: (String) -> Unit,
    placeholder: String,
    divider: Boolean = true,
    keyboardType: KeyboardType = KeyboardType.Text,
    capitalization: KeyboardCapitalization = KeyboardCapitalization.Sentences,
    singleLine: Boolean = true,
    minLines: Int = 1,
    focusRequester: FocusRequester? = null,
    onDone: (() -> Unit)? = null,
    trailing: @Composable () -> Unit = {},
) = Column {
    PlainTextField(
        value, onValueChange, placeholder,
        keyboardType = keyboardType, capitalization = capitalization, singleLine = singleLine, minLines = minLines,
        focusRequester = focusRequester, onDone = onDone,
    ) { field ->
        Row(
            Modifier.fillMaxWidth().heightIn(min = 52.dp).padding(horizontal = 16.dp, vertical = 10.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(12.dp),
        ) {
            Box(Modifier.weight(1f)) { field() }
            trailing()
        }
    }
    if (divider) VinariumDivider(Modifier.padding(start = 16.dp))
}

/** A field on a grey rounded ground, as `.textFieldStyle(.roundedBorder)`. */
@Composable
fun RoundedTextField(
    value: String,
    onValueChange: (String) -> Unit,
    placeholder: String,
    modifier: Modifier = Modifier,
    keyboardType: KeyboardType = KeyboardType.Text,
    capitalization: KeyboardCapitalization = KeyboardCapitalization.Sentences,
    focusRequester: FocusRequester? = null,
    leadingSymbol: String? = null,
    imeAction: ImeAction = ImeAction.Done,
    /** Shows a cross at the end of a field with something in it. */
    onClear: (() -> Unit)? = null,
    onDone: (() -> Unit)? = null,
) = PlainTextField(
    value,
    onValueChange,
    placeholder,
    modifier,
    keyboardType = keyboardType,
    capitalization = capitalization,
    focusRequester = focusRequester,
    imeAction = imeAction,
    onDone = onDone,
) { field ->
    val colors = Vinarium.colors
    // Drawn inside the field: its margins and its icon take the tap too.
    Row(
        Modifier.fillMaxWidth().clip(RoundedCornerShape(12.dp)).background(colors.secondaryGroupedBackground).padding(horizontal = 14.dp, vertical = 12.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(10.dp),
    ) {
        if (leadingSymbol != null) Icon(Symbol(leadingSymbol), null, Modifier.size(20.dp), tint = colors.accent)
        Box(Modifier.weight(1f)) { field() }
        if (onClear != null && value.isNotEmpty()) {
            // A finger's width around a small cross, without making the field taller.
            Box(Modifier.size(20.dp).wrapContentSize(unbounded = true)) {
                Box(Modifier.size(44.dp).clickable(null, null, role = Role.Button, onClick = onClear), contentAlignment = Alignment.Center) {
                    Icon(Symbol("xmark.circle.fill"), L("Effacer"), Modifier.size(20.dp), tint = colors.tertiaryLabel)
                }
            }
        }
    }
}

/** An iOS switch: green when on. */
@Composable
fun VinariumSwitch(checked: Boolean, onCheckedChange: (Boolean) -> Unit, enabled: Boolean = true) {
    val colors = Vinarium.colors
    Switch(
        checked,
        onCheckedChange,
        enabled = enabled,
        colors = SwitchDefaults.colors(
            checkedThumbColor = Color.White,
            checkedTrackColor = colors.green,
            checkedBorderColor = colors.green,
            uncheckedThumbColor = Color.White,
            uncheckedTrackColor = colors.fill,
            uncheckedBorderColor = colors.fill,
        ),
        thumbContent = null,
    )
}

@Preview(showBackground = true)
@Composable
private fun FormsPreview() = PreviewSurface {
    Column(Modifier.padding(vertical = 16.dp)) {
        FormSection(header = "Vin", footer = "Vingt caractères au plus.") {
            FormRow { PlainTextField("Meursault", {}, "Nom") }
            FormRow(divider = false) {
                Text("Favori", Modifier.weight(1f))
                VinariumSwitch(true, {})
            }
        }
        RoundedTextField("", {}, "Rechercher", Modifier.padding(16.dp), leadingSymbol = "magnifyingglass")
    }
}
