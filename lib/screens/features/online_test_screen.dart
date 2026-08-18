import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/app_colors.dart';
import '../../models/app_models.dart';
import '../../providers/app_data_provider.dart';
import '../../widgets/feature_scaffold.dart';

class OnlineTestScreen extends StatelessWidget {
  const OnlineTestScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final data = context.watch<AppDataProvider>();
    final tests = data.onlineTests;

    return FeatureScaffold(
      title: 'Online Test',
      onRefresh: data.refresh,
      body: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(12),
        itemCount: tests.length,
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (context, i) {
          final test = tests[i];
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          test.title,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color:
                              (test.isCompleted
                                      ? AppColors.success
                                      : AppColors.brandYellowDark)
                                  .withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          test.isCompleted ? 'COMPLETED' : 'PENDING',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: test.isCompleted
                                ? AppColors.success
                                : AppColors.brandYellowDark,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${test.subject} • ${test.date} • ${test.durationMinutes} mins • ${test.totalMarks} marks',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.inkSoft,
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (test.isCompleted)
                    Text(
                      'Score: ${test.scoreObtained}/${test.totalMarks}',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        color: AppColors.tileOnlineTest,
                      ),
                    )
                  else
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.tileOnlineTest,
                          foregroundColor: AppColors.white,
                        ),
                        onPressed: () => _startTest(context, data, test),
                        child: const Text('Start Test'),
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _startTest(
    BuildContext context,
    AppDataProvider data,
    OnlineTestItem test,
  ) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(test.title),
        content: Text(
          'This is a mock test screen. Submit to record a sample score out of ${test.totalMarks}.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              data.submitOnlineTestScore(test, (test.totalMarks * 0.8).round());
              Navigator.pop(context);
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(const SnackBar(content: Text('Test submitted!')));
            },
            child: const Text('Submit'),
          ),
        ],
      ),
    );
  }
}
