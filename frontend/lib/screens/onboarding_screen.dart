import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../services/news_api_client.dart';
import '../services/alert_api_client.dart';
import '../services/weather_api_client.dart';
import '../services/monitoring_station_api_client.dart';
import '../services/evacuation_location_api_client.dart';
import 'titik_evakuasi_screen.dart';
import 'home_placeholder_screen.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({
    super.key,
    this.newsApiClient,
    this.alertApiClient,
    this.weatherApiClient,
    this.monitoringStationApiClient,
    this.evacuationLocationApiClient,
    this.evacuationOriginProvider,
  });
  final NewsApiClient? newsApiClient;
  final AlertApiClient? alertApiClient;
  final WeatherApiClient? weatherApiClient;
  final MonitoringStationApiClient? monitoringStationApiClient;
  final EvacuationLocationApiClient? evacuationLocationApiClient;
  final EvacuationOriginProvider? evacuationOriginProvider;
  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  static const _slides = [
    _Slide(
      'assets/images/ilustrasi_onboarding_3.png',
      'Hai, Selamat Datang!',
      'Sistem Peringatan Dini Banjir Sumatra Barat membantu Anda mengenali informasi kebencanaan dan bersiap lebih awal.',
    ),
    _Slide(
      'assets/images/ilustrasi_onboarding_1.png',
      'Informasi Banjir Terkini',
      'Kenali status siaga dan informasi banjir di wilayah Sumatra Barat. Data pemantauan tersedia setelah sumber resmi terintegrasi.',
    ),
    _Slide(
      'assets/images/ilustrasi_onboarding_2.png',
      'Pantau Curah Hujan',
      'Informasi cuaca dan curah hujan membantu Anda tetap waspada terhadap potensi banjir.',
    ),
  ];
  final _controller = PageController();
  int _page = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  WidgetBuilder _homeBuilder() =>
      (_) => HomePlaceholderScreen(
        newsApiClient: widget.newsApiClient,
        alertApiClient: widget.alertApiClient,
        weatherApiClient: widget.weatherApiClient,
        monitoringStationApiClient: widget.monitoringStationApiClient,
        evacuationLocationApiClient: widget.evacuationLocationApiClient,
        evacuationOriginProvider: widget.evacuationOriginProvider,
      );

  void _start() {
    final homeBuilder = _homeBuilder();
    final route = MediaQuery.disableAnimationsOf(context)
        ? MaterialPageRoute<void>(builder: homeBuilder)
        : MaterialPageRoute<void>(
            builder: (_) => _OpeningTransitionScreen(homeBuilder: homeBuilder),
          );
    Navigator.of(context).pushReplacement(route);
  }

  void _next() => _controller.nextPage(
    duration: const Duration(milliseconds: 260),
    curve: Curves.easeOut,
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppTheme.surface,
    body: SafeArea(
      child: PageView.builder(
        controller: _controller,
        itemCount: _slides.length,
        onPageChanged: (value) => setState(() => _page = value),
        itemBuilder: (context, index) => LayoutBuilder(
          builder: (context, box) =>
              box.maxWidth >= 760 ? _wide(index, box) : _mobile(index),
        ),
      ),
    ),
  );

  Widget _mobile(int index) => Column(
    children: [
      Expanded(
        flex: 5,
        child: _Illustration(path: _slides[index].image, radius: 0),
      ),
      Expanded(flex: 5, child: _content(index, horizontal: 28, compact: true)),
    ],
  );

  Widget _wide(int index, BoxConstraints box) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 1120, maxHeight: 720),
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Row(
          children: [
            Expanded(
              flex: 11,
              child: _Illustration(path: _slides[index].image, radius: 28),
            ),
            const SizedBox(width: 36),
            Expanded(
              flex: 9,
              child: _content(
                index,
                horizontal: 12,
                compact: box.maxHeight < 640,
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _content(
    int index, {
    required double horizontal,
    required bool compact,
  }) {
    final slide = _slides[index];
    final last = index == _slides.length - 1;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        horizontal,
        compact ? 12 : 24,
        horizontal,
        12,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Dots(count: _slides.length, selected: _page),
          SizedBox(height: compact ? 12 : 24),
          Row(
            children: [
              Image.asset(
                'assets/images/logo_aplikasi.png',
                width: 44,
                height: 44,
                fit: BoxFit.contain,
                semanticLabel: 'Logo aplikasi',
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Peringatan Dini Banjir\nSumatra Barat',
                  style: TextStyle(
                    color: AppTheme.primary,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: compact ? 10 : 20),
          Text(
            slide.title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 24,
              height: 1.2,
              fontWeight: FontWeight.w700,
              color: AppTheme.textPrimary,
            ),
          ),
          SizedBox(height: compact ? 8 : 14),
          Text(
            slide.description,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 16,
              height: 1.45,
              color: AppTheme.textPrimary,
            ),
          ),
          SizedBox(height: compact ? 14 : 24),
          if (last)
            ElevatedButton(onPressed: _start, child: const Text('Mulai'))
          else
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _start,
                    child: const Text('Lewati'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: _next,
                    child: const Text('Lanjut'),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _Illustration extends StatelessWidget {
  const _Illustration({required this.path, required this.radius});
  final String path;
  final double radius;
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(radius),
    child: Image.asset(
      path,
      width: double.infinity,
      fit: BoxFit.cover,
      semanticLabel: 'Ilustrasi kesiapsiagaan banjir',
    ),
  );
}

class _Dots extends StatelessWidget {
  const _Dots({required this.count, required this.selected});
  final int count;
  final int selected;
  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Halaman ${selected + 1} dari $count',
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(count, (index) {
        final active = index == selected;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          width: active ? 42 : 12,
          height: 12,
          margin: const EdgeInsets.symmetric(horizontal: 5),
          decoration: BoxDecoration(
            color: active ? AppTheme.primary : const Color(0xFF9FC8F2),
            borderRadius: BorderRadius.circular(12),
          ),
        );
      }),
    ),
  );
}

class _Slide {
  const _Slide(this.image, this.title, this.description);
  final String image;
  final String title;
  final String description;
}

class _OpeningTransitionScreen extends StatefulWidget {
  const _OpeningTransitionScreen({required this.homeBuilder});

  final WidgetBuilder homeBuilder;

  @override
  State<_OpeningTransitionScreen> createState() =>
      _OpeningTransitionScreenState();
}

class _OpeningTransitionScreenState extends State<_OpeningTransitionScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _appearance;
  bool _navigated = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 620),
    )..addStatusListener(_onAnimationStatus);
    _appearance = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );
    _controller.forward();
  }

  void _onAnimationStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) _showHome();
  }

  void _showHome() {
    if (!mounted || _navigated) return;
    _navigated = true;
    Navigator.of(context)
        .pushReplacement(MaterialPageRoute<void>(builder: widget.homeBuilder));
  }

  @override
  void dispose() {
    _controller
      ..removeStatusListener(_onAnimationStatus)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    key: const Key('opening-transition'),
    backgroundColor: Colors.white,
    body: Center(
      child: FadeTransition(
        opacity: _appearance,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.86, end: 1).animate(_appearance),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Image.asset(
                'assets/images/logo_aplikasi.png',
                key: const Key('opening-logo'),
                width: 156,
                height: 156,
                fit: BoxFit.contain,
                semanticLabel: 'Logo aplikasi',
              ),
              const SizedBox(height: 12),
              const Text(
                'Peringatan Dini Banjir',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppTheme.primary,
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Sumatra Barat',
                style: TextStyle(color: AppTheme.textPrimary, fontSize: 16),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
