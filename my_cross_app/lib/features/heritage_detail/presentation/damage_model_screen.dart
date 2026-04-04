import 'package:flutter/material.dart';
import 'package:my_cross_app/core/ui/widgets/ambient_background.dart';
import 'package:my_cross_app/core/ui/widgets/section.dart';
import 'package:my_cross_app/core/ui/widgets/yellow_nav_button.dart';
import 'package:my_cross_app/core/widgets/responsive_page.dart';
import 'damage_map_preview_screen.dart';

class DamageModelScreen extends StatefulWidget {
  static const route = '/damage-model';

  const DamageModelScreen({super.key});

  @override
  State<DamageModelScreen> createState() => _DamageModelScreenState();
}

class _DamageModelScreenState extends State<DamageModelScreen> {
  String _pred = 'A';
  bool _rule = true;
  bool _tflite = false;
  bool _llm = false;

  final _management = TextEditingController();

  @override
  void dispose() {
    _management.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      extendBody: true,
      appBar: AppBar(
        title: const Text('Damage Grade and Actions'),
      ),
      body: AmbientBackground(
        child: SafeArea(
          child: ResponsivePage(
            maxWidth: 900,
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Section(
                  title: 'Damage Grade',
                  child: Row(
                    children: [
                      const Text('Predicted grade:'),
                      const SizedBox(width: 12),
                      DropdownButton<String>(
                        value: _pred,
                        items: const [
                          DropdownMenuItem(value: 'A', child: Text('A')),
                          DropdownMenuItem(value: 'B', child: Text('B')),
                          DropdownMenuItem(value: 'C', child: Text('C')),
                          DropdownMenuItem(value: 'D', child: Text('D')),
                          DropdownMenuItem(value: 'E', child: Text('E')),
                          DropdownMenuItem(value: 'F', child: Text('F')),
                        ],
                        onChanged: (value) => setState(() => _pred = value!),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Section(
                  title: 'Applied Models',
                  child: Wrap(
                    spacing: 12,
                    children: [
                      FilterChip(
                        label: const Text('Rules'),
                        selected: _rule,
                        onSelected: (value) => setState(() => _rule = value),
                      ),
                      FilterChip(
                        label: const Text('Image Classifier'),
                        selected: _tflite,
                        onSelected: (value) => setState(() => _tflite = value),
                      ),
                      FilterChip(
                        label: const Text('LLM Summary'),
                        selected: _llm,
                        onSelected: (value) => setState(() => _llm = value),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Section(
                  title: 'Management Plan',
                  child: TextField(
                    controller: _management,
                    minLines: 3,
                    maxLines: 6,
                    decoration: const InputDecoration(
                      hintText:
                          'Example: monitor cracks, reinforce joints, and schedule follow-up inspection.',
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.arrow_back),
                        label: const Text('Back to Detail Survey'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: YellowNavButton(
                        label: 'Next (Damage Map Preview)',
                        onTap: () => Navigator.pushNamed(
                          context,
                          DamageMapPreviewScreen.route,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
