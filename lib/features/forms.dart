import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../data/calendar.dart';
import '../data/models.dart';
import '../data/store.dart';
import '../theme/falimees_theme.dart';

class FormFieldSpec {
  const FormFieldSpec(
    this.key,
    this.title, {
    this.type = 'text',
    this.required = true,
    this.initial,
    this.choices,
    this.help,
    this.earliest,
  });
  final String key, title, type;
  final bool required;
  final dynamic initial;
  final Map<String, String>? choices;
  final String? help, earliest;
}

Future<JsonRow?> showCommandForm(
  BuildContext context,
  FalimeesStore store, {
  required String title,
  required String action,
  List<FormFieldSpec> fields = const [],
  JsonRow initial = const {},
  JsonRow Function(JsonRow)? transform,
  String? description,
  String button = 'Save',
  Future<JsonRow> Function(JsonRow)? submit,
}) => showDialog<JsonRow>(
  context: context,
  barrierDismissible: false,
  builder: (_) => CommandForm(
    store: store,
    title: title,
    action: action,
    fields: fields,
    initial: initial,
    transform: transform,
    description: description,
    button: button,
    submit: submit,
  ),
);

class CommandForm extends StatefulWidget {
  const CommandForm({
    super.key,
    required this.store,
    required this.title,
    required this.action,
    required this.fields,
    required this.initial,
    this.transform,
    this.description,
    required this.button,
    this.submit,
  });
  final FalimeesStore store;
  final String title, action, button;
  final List<FormFieldSpec> fields;
  final JsonRow initial;
  final JsonRow Function(JsonRow)? transform;
  final String? description;
  final Future<JsonRow> Function(JsonRow)? submit;
  @override
  State<CommandForm> createState() => _CommandFormState();
}

class _CommandFormState extends State<CommandForm> {
  final _form = GlobalKey<FormState>();
  final _controllers = <String, TextEditingController>{};
  final JsonRow _choices = {};
  final Map<String, String> _timestamps = {};
  String _requestId = const Uuid().v4();
  bool _busy = false;
  String? _error;
  @override
  void initState() {
    super.initState();
    for (final f in widget.fields) {
      final value = f.initial ?? widget.initial[f.key];
      if (f.type == 'choice' || f.type == 'bool') {
        _choices[f.key] = value ?? (f.type == 'bool' ? false : null);
      } else {
        _controllers[f.key] = TextEditingController(
          text: f.type == 'date' && value != null
              ? dateLabel(value)
              : value?.toString() ?? '',
        );
      }
    }
  }

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  void edited() {
    _requestId = const Uuid().v4();
  }

  CalendarBounds limits(FormFieldSpec f) => boundsFor(
    f.key,
    DateTime.now(),
    kind: _choices['kind'] ?? widget.initial['kind'],
    departure: _timestamps['departure'],
    earliest: f.earliest,
  );

  String? dateError(FormFieldSpec f) {
    final bounds = limits(f);
    final value = f.type == 'datetime'
        ? wallTime(_timestamps[f.key])
        : parseDisplayDay(_controllers[f.key]!.text);
    return bounds.contains(value) ? null : bounds.message;
  }

  Future<void> pickDate(FormFieldSpec f) async {
    final bounds = limits(f);
    if (bounds.first.isAfter(bounds.last)) {
      setState(() => _error = bounds.message);
      return;
    }
    final now = hostelTime(DateTime.now());
    final current = bounds.clamp(
      wallTime(_timestamps[f.key]) ??
          parseDisplayDay(_controllers[f.key]!.text) ??
          now,
    );
    final picked = await showDatePicker(
      context: context,
      currentDate: now,
      initialDate: current,
      firstDate: bounds.first,
      lastDate: bounds.last,
      helpText: f.title,
    );
    if (picked == null || !mounted) return;
    final date = calendarDay(picked);
    if (f.type == 'datetime') {
      final low = date == calendarDay(bounds.first)
          ? bounds.first.hour * 60 + bounds.first.minute
          : 0;
      final high = date == calendarDay(bounds.last)
          ? bounds.last.hour * 60 + bounds.last.minute
          : 1439;
      final initial = (current.hour * 60 + current.minute).clamp(low, high);
      final minutes = await showDialog<int>(
        context: context,
        builder: (_) => _TimeDialog(low, high, initial),
      );
      if (minutes == null || !mounted) return;
      final value = date.add(Duration(minutes: minutes));
      if (!limits(f).contains(value)) {
        setState(() => _error = limits(f).message);
        return;
      }
      _timestamps[f.key] = value.subtract(istOffset).toIso8601String();
      _controllers[f.key]!.text = dateLabel(_timestamps[f.key], time: true);
      if (f.key == 'departure' &&
          _timestamps.containsKey('return') &&
          !wallTime(_timestamps['return'])!.isAfter(value)) {
        _timestamps.remove('return');
        _controllers['return']!.clear();
      }
    } else {
      _controllers[f.key]!.text = dateLabel(dateInput(date));
    }
    edited();
    setState(() => _error = null);
  }

  Future<void> save() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final values = <String, dynamic>{...widget.initial};
      for (final f in widget.fields) {
        if (f.type == 'date') {
          values[f.key] = dateInput(
            parseDisplayDay(_controllers[f.key]!.text)!,
          );
          continue;
        }
        if (f.type == 'datetime') {
          values[f.key] = _timestamps[f.key];
          continue;
        }
        final value = (f.type == 'choice' || f.type == 'bool')
            ? _choices[f.key]
            : _controllers[f.key]!.text.trim();
        values[f.key] = f.type == 'money'
            ? (value == '' && !f.required ? 0 : parsePaise(value as String))
            : f.type == 'number'
            ? int.parse(value as String)
            : value;
      }
      final payload = widget.transform?.call(values) ?? values;
      final result = widget.submit != null
          ? await widget.submit!(payload)
          : await widget.store.command(
              widget.action,
              payload,
              requestId: _requestId,
            );
      if (mounted) Navigator.pop(context, result);
    } catch (e) {
      if (mounted) setState(() => _error = readableError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(
      widget.title,
      style: Theme.of(context).textTheme.headlineMedium,
    ),
    content: SizedBox(
      width: 470,
      child: SingleChildScrollView(
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.description != null) ...[
                Text(widget.description!),
                const SizedBox(height: 20),
              ],
              for (final f in widget.fields)
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: buildField(f),
                ),
              if (_error != null)
                Semantics(
                  liveRegion: true,
                  child: Text(
                    _error!,
                    style: const TextStyle(color: Palette.error),
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: _busy ? null : () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: _busy ? null : save,
        child: _busy
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Text(widget.button),
      ),
    ],
  );
  Widget buildField(FormFieldSpec f) {
    if (f.type == 'bool') {
      return CheckboxListTile(
        contentPadding: EdgeInsets.zero,
        value: _choices[f.key] == true,
        onChanged: _busy
            ? null
            : (v) {
                setState(() => _choices[f.key] = v);
                edited();
              },
        title: Text(f.title),
        subtitle: f.help == null ? null : Text(f.help!),
      );
    }
    if (f.type == 'choice') {
      return DropdownButtonFormField<String>(
        initialValue: _choices[f.key],
        isExpanded: true,
        decoration: InputDecoration(labelText: f.title, helperText: f.help),
        items: (f.choices ?? {}).entries
            .map(
              (e) => DropdownMenuItem(
                value: e.key,
                child: Text(e.value, overflow: TextOverflow.ellipsis),
              ),
            )
            .toList(),
        onChanged: _busy
            ? null
            : (v) {
                _choices[f.key] = v;
                if (f.key == 'kind' && _controllers.containsKey('due_on')) {
                  _controllers['due_on']!.text = dateLabel(dateInput());
                }
                edited();
              },
        validator: (v) =>
            f.required && (v == null || v.isEmpty) ? 'Choose an option.' : null,
      );
    }
    return TextFormField(
      controller: _controllers[f.key],
      enabled:
          !_busy && (f.key != 'return' || _timestamps.containsKey('departure')),
      readOnly: f.type == 'date' || f.type == 'datetime',
      onTap: f.type == 'date' || f.type == 'datetime'
          ? () => pickDate(f)
          : null,
      onChanged: (_) => edited(),
      maxLines: f.type == 'multiline' ? 3 : 1,
      obscureText: f.type == 'password',
      keyboardType: f.type == 'money'
          ? const TextInputType.numberWithOptions(decimal: true)
          : f.type == 'number'
          ? TextInputType.number
          : f.type == 'email'
          ? TextInputType.emailAddress
          : TextInputType.text,
      decoration: InputDecoration(
        labelText: f.title,
        helperText: f.key == 'return' && !_timestamps.containsKey('departure')
            ? 'Select departure first'
            : f.help,
        errorMaxLines: 3,
        prefixText: f.type == 'money' ? '₹ ' : null,
        suffixIcon: f.type == 'date' || f.type == 'datetime'
            ? const Icon(Icons.calendar_today_outlined)
            : null,
      ),
      validator: (v) {
        if (f.required && (v == null || v.trim().isEmpty)) {
          return 'This field is required.';
        }
        if (v == null || v.trim().isEmpty) return null;
        if (f.type == 'date' || f.type == 'datetime') return dateError(f);
        if (f.type == 'money') {
          try {
            parsePaise(v);
          } catch (_) {
            return 'Enter an amount with up to two decimal places.';
          }
        }
        if (f.type == 'number' && int.tryParse(v) == null) {
          return 'Enter a whole number.';
        }
        if (f.type == 'email' &&
            !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(v)) {
          return 'Enter a valid email.';
        }
        return null;
      },
    );
  }
}

Future<void> confirmCommand(
  BuildContext context,
  FalimeesStore store,
  String title,
  String action,
  JsonRow payload, {
  String? description,
  bool reason = false,
}) async {
  await showCommandForm(
    context,
    store,
    title: title,
    action: action,
    initial: payload,
    description: description,
    fields: reason
        ? const [
            FormFieldSpec(
              'note',
              'Reason / verification reference',
              type: 'multiline',
            ),
          ]
        : const [],
    button: title,
  );
}

/// The stock time picker cannot disable individual minutes.
class _TimeDialog extends StatefulWidget {
  const _TimeDialog(this.low, this.high, this.initial);
  final int low, high, initial;
  @override
  State<_TimeDialog> createState() => _TimeDialogState();
}

class _TimeDialogState extends State<_TimeDialog> {
  late int selected = widget.initial;
  @override
  Widget build(BuildContext context) {
    final hour = selected ~/ 60;
    final first = hour == widget.low ~/ 60 ? widget.low % 60 : 0;
    final last = hour == widget.high ~/ 60 ? widget.high % 60 : 59;
    Widget dropdown(
      String label,
      int value,
      int low,
      int high,
      ValueChanged<int> onChanged,
    ) => SizedBox(
      width: 112,
      child: DropdownButtonFormField<int>(
        key: ValueKey('$label-$hour-$value'),
        initialValue: value,
        isExpanded: true,
        decoration: InputDecoration(labelText: label),
        items: [
          for (int i = low; i <= high; i++)
            DropdownMenuItem(
              value: i,
              child: Text(i.toString().padLeft(2, '0')),
            ),
        ],
        onChanged: (v) {
          if (v != null) setState(() => onChanged(v));
        },
      ),
    );
    return AlertDialog(
      title: const Text('Time in IST'),
      content: SingleChildScrollView(
        child: Wrap(
          spacing: 8,
          runSpacing: 10,
          children: [
            dropdown(
              'Hour (24h)',
              hour,
              widget.low ~/ 60,
              widget.high ~/ 60,
              (h) => selected = (h * 60 + selected % 60).clamp(
                widget.low,
                widget.high,
              ),
            ),
            dropdown(
              'Minute',
              selected % 60,
              first,
              last,
              (m) => selected = hour * 60 + m,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, selected),
          child: const Text('Set time'),
        ),
      ],
    );
  }
}
