import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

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
  });
  final String key, title, type;
  final bool required;
  final dynamic initial;
  final Map<String, String>? choices;
  final String? help;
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
          text: value?.toString() ?? '',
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

  Future<void> pickDate(FormFieldSpec f) async {
    final current =
        DateTime.tryParse(_controllers[f.key]!.text) ?? DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(1900),
      lastDate: DateTime(2100),
    );
    if (date == null || !mounted) return;
    if (f.type == 'datetime') {
      final time = await showTimePicker(
        context: context,
        initialTime: TimeOfDay.fromDateTime(current),
      );
      if (time == null || !mounted) return;
      final value = DateTime.utc(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      ).subtract(const Duration(hours: 5, minutes: 30));
      _controllers[f.key]!.text = value.toIso8601String();
    } else {
      _controllers[f.key]!.text = dateInput(date);
    }
    edited();
    setState(() {});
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
                edited();
              },
        validator: (v) =>
            f.required && (v == null || v.isEmpty) ? 'Choose an option.' : null,
      );
    }
    return TextFormField(
      controller: _controllers[f.key],
      enabled: !_busy,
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
        helperText: f.help,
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
