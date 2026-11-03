import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../services/news_api_client.dart';
import '../services/alert_api_client.dart';
import '../services/weather_api_client.dart';
import '../services/monitoring_station_api_client.dart';
import '../services/evacuation_location_api_client.dart';
import 'titik_evakuasi_screen.dart';
import 'home_placeholder_screen.dart';
import 'home_web_screen.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({
    super.key,
    this.newsApiClient,
    this.alertApiClient,
    this.weatherApiClient,
    this.monitoringStationApiClient,
    this.evacuationLocationApiClient,
    this.evacuationOriginProvider,
    this.isWeb,
  });
  final NewsApiClient? newsApiClient;
  final AlertApiClient? alertApiClient;
  final WeatherApiClient? weatherApiClient;
  final MonitoringStationApiClient? monitoringStationApiClient;
  final EvacuationLocationApiClient? evacuationLocationApiClient;
  final EvacuationOriginProvider? evacuationOriginProvider;
  @visibleForTesting
  final bool? isWeb;
  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  static const _slides = [
    _Slide(
      'assets/images/ilustrasi_onboarding_1.png',
      'Informasi Terupdate Banjir',
      'Dapatkan informasi mengenai kondisi banjir dan peringatan dini secara cepat.',
    ),
    _Slide(
      'assets/images/ilustrasi_onboarding_2.png',
      'Pantau Curah Hujan',
      'Pantau kondisi dan perubahan cuaca untuk membantu kamu tetap waspada terhadap potensi banjir.',
    ),
    _Slide(
      'assets/images/ilustrasi_onboarding_3.png',
      'Hai, Selamat Datang!',
      'Selamat datang di Sistem Peringatan Dini Banjir Sumatra Barat.',
    ),
  ];
  final _controller = PageController();
  int _page = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  WidgetBuilder _homeBuilder() {
    if (widget.isWeb ?? kIsWeb) {
      return (_) => HomeWebScreen(
        newsApiClient: widget.newsApiClient,
        alertApiClient: widget.alertApiClient,
        weatherApiClient: widget.weatherApiClient,
        monitoringStationApiClient: widget.monitoringStationApiClient,
        evacuationLocationApiClient: widget.evacuationLocationApiClient,
        evacuationOriginProvider: widget.evacuationOriginProvider,
      );
    }
    return (_) => HomePlaceholderScreen(
      newsApiClient: widget.newsApiClient,
      alertApiClient: widget.alertApiClient,
      weatherApiClient: widget.weatherApiClient,
      monitoringStationApiClient: widget.monitoringStationApiClient,
      evacuationLocationApiClient: widget.evacuationLocationApiClient,
      evacuationOriginProvider: widget.evacuationOriginProvider,
    );
  }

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
  Widget build(BuildContext context) {
    if (widget.isWeb ?? kIsWeb) return _webWelcome();
    return Scaffold(
    backgroundColor: Colors.white,
    body: PageView.builder(
      controller: _controller,
      itemCount: _slides.length,
      onPageChanged: (value) => setState(() => _page = value),
      itemBuilder: (context, index) => LayoutBuilder(
        builder: (context, constraints) {
          // The mobile composition is centered on wider browser windows.
          final maxWidth = constraints.maxWidth > 560
              ? 460.0
              : constraints.maxWidth;
          return Center(
            child: SizedBox(
              width: maxWidth,
              height: constraints.maxHeight,
              child: _onboardingPage(index),
            ),
          );
        },
      ),
    ),
    );
  }

  Widget _webWelcome() => Scaffold(
    key: const Key('welcome-web-screen'),
    backgroundColor: const Color(0xFFF6FAFE),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1320),
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              children: [
                Row(
                  children: [
                    Image.asset(
                      'assets/images/logo-transparant.png',
                      width: 58,
                      height: 58,
                      fit: BoxFit.contain,
                      semanticLabel: 'Logo Sumatera Barat',
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Sistem Peringatan Dini Banjir',
                            style: TextStyle(
                              color: AppTheme.primary,
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            'Sumatera Barat',
                            style: TextStyle(
                              color: AppTheme.textSecondary,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Expanded(
                  child: PageView.builder(
                    controller: _controller,
                    itemCount: _slides.length,
                    onPageChanged: (value) => setState(() => _page = value),
                    itemBuilder: (context, index) => LayoutBuilder(
                      builder: (context, constraints) {
                        final desktop = constraints.maxWidth >= 860;
                        final illustration = SizedBox.expand(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(28),
                            child: Image.asset(
                              _slides[index].image,
                              fit: BoxFit.contain,
                              semanticLabel:
                                  'Ilustrasi kesiapsiagaan banjir Sumatera Barat',
                            ),
                          ),
                        );
                        final introduction = _webWelcomeCopy(index);
                        if (desktop) {
                          return Row(
                            children: [
                              Expanded(flex: 6, child: illustration),
                              const SizedBox(width: 36),
                              Expanded(flex: 5, child: introduction),
                            ],
                          );
                        }
                        return Column(
                          children: [
                            Expanded(flex: 5, child: illustration),
                            const SizedBox(height: 14),
                            Expanded(flex: 5, child: introduction),
                          ],
                        );
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  Widget _webWelcomeCopy(int index) {
    final slide = _slides[index];
    final last = index == _slides.length - 1;
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxHeight < 360;
        final spacing = compact ? 12.0 : 26.0;
        return Container(
          key: const Key('welcome-web-copy'),
          width: double.infinity,
          padding: EdgeInsets.all(compact ? 18 : 28),
          decoration: BoxDecoration(
            color: const Color(0xFFE5F1F6),
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: const Color(0xFFB7CCDE)),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(child: _Dots(count: _slides.length, selected: _page)),
              SizedBox(height: spacing),
              Text(
                slide.title,
                style: TextStyle(
                  color: AppTheme.textPrimary,
                  fontSize: compact ? 24 : 30,
                  height: 1.16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              SizedBox(height: compact ? 8 : 14),
              Text(
                slide.description,
                style: TextStyle(
                  color: AppTheme.textPrimary,
                  fontSize: compact ? 14 : 16,
                  height: 1.45,
                ),
              ),
              SizedBox(height: compact ? 12 : 28),
              if (last)
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    key: const Key('welcome-web-start'),
                    onPressed: _start,
                    child: const Text('Mulai'),
                  ),
                )
              else
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        key: const Key('welcome-web-skip'),
                        onPressed: _start,
                        child: const Text('Lewati'),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: ElevatedButton(
                        key: const Key('welcome-web-next'),
                        onPressed: _next,
                        child: const Text('Lanjut'),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _onboardingPage(int index) {
    final slide = _slides[index];
    final last = index == _slides.length - 1;
    return LayoutBuilder(
      builder: (context, constraints) {
        final height = constraints.maxHeight;
        // Panel dipendekkan agar perahu dan korban evakuasi lebih terlihat.
        // Tinggi minimum menjaga teks serta tombol tetap muat di HP.
        final panelHeight = (height * 0.285).clamp(225.0, 285.0);
        // Foto WAJIB berlanjut di belakang lengkungan kiri. Jika hanya
        // menutupi bagian atas, sudut lengkung terlihat putih di atas putih.
        final imageHeight = height - panelHeight + 190;
        // Fokus gambar tetap seperti revisi sebelumnya; panel lebih pendek
        // sehingga bagian bawah foto pada ketiga slide lebih terlihat.
        final imageAlignment = switch (index) {
          0 => const Alignment(0.0, 0.55),
          1 => const Alignment(0.0, 0.20),
          _ => Alignment.center,
        };
        return Stack(
          fit: StackFit.expand,
          children: [
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: imageHeight,
              child: Image.asset(
                slide.image,
                fit: BoxFit.cover,
                alignment: imageAlignment,
                filterQuality: FilterQuality.high,
                semanticLabel: 'Foto informasi kesiapsiagaan banjir',
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: panelHeight,
              child: Container(
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(165),
                    topRight: Radius.zero,
                  ),
                ),
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 16, 24, 20),
                    child: Column(
                      children: [
                        _Dots(count: _slides.length, selected: _page),
                        const Spacer(),
                        Text(
                          slide.title,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 22,
                            height: 1.18,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          slide.description,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 15,
                            height: 1.45,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        const Spacer(),
                        SizedBox(
                          height: 48,
                          child: last
                              ? SizedBox(
                                  width: double.infinity,
                                  child: ElevatedButton(
                                    onPressed: _start,
                                    child: const Text('Mulai'),
                                  ),
                                )
                              : Row(
                                  children: [
                                    Expanded(
                                      child: OutlinedButton(
                                        onPressed: _start,
                                        child: const Text('Lewati'),
                                      ),
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: ElevatedButton(
                                        onPressed: _next,
                                        child: const Text('Lanjut'),
                                      ),
                                    ),
                                  ],
                                ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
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
  late final Animation<double> _logoFade;
  late final Animation<double> _logoScale;
  late final Animation<double> _titleFade;
  late final Animation<double> _subtitleFade;
  bool _navigated = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2350),
    )..addStatusListener(_onAnimationStatus);

    _logoFade = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.06, 0.38, curve: Curves.easeOut),
    );
    _logoScale = Tween<double>(begin: 0.76, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.06, 0.47, curve: Curves.easeOutBack),
      ),
    );
    _titleFade = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.34, 0.64, curve: Curves.easeOut),
    );
    _subtitleFade = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.50, 0.78, curve: Curves.easeOut),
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
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          // Cahaya biru lembut; tetap di belakang logo dan tidak menutupi logo.
          final glowStrength = _logoFade.value;
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 212,
                height: 184,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Container(
                      width: 205,
                      height: 175,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [
                            AppTheme.primary.withValues(
                              alpha: 0.13 * glowStrength,
                            ),
                            AppTheme.primary.withValues(
                              alpha: 0.035 * glowStrength,
                            ),
                            Colors.transparent,
                          ],
                          stops: const [0, 0.58, 1],
                        ),
                      ),
                    ),
                    Opacity(
                      opacity: _logoFade.value,
                      child: Transform.scale(
                        scale: _logoScale.value,
                        child: Image.asset(
                          'assets/images/logo_aplikasi.png',
                          key: const Key('opening-logo'),
                          width: 156,
                          height: 156,
                          fit: BoxFit.contain,
                          semanticLabel: 'Logo aplikasi',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Opacity(
                opacity: _titleFade.value,
                child: Transform.translate(
                  offset: Offset(0, 12 * (1 - _titleFade.value)),
                  child: const Text(
                    'Peringatan Dini Banjir',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppTheme.primary,
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Opacity(
                opacity: _subtitleFade.value,
                child: Transform.translate(
                  offset: Offset(0, 9 * (1 - _subtitleFade.value)),
                  child: const Text(
                    'Sumatra Barat',
                    style: TextStyle(color: AppTheme.textPrimary, fontSize: 16),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    ),
  );
}
