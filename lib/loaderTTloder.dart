import 'package:flutter/material.dart';

class SportChallengeFullscreenLoader extends StatelessWidget {
  final double progress;

  const SportChallengeFullscreenLoader({
    super.key,
    required this.progress,
  });

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: IgnorePointer(
        ignoring: false,
        child: Container(
          color: Colors.black,
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              Image.asset(
                'assets/images/sport_loader_bg.png',
                fit: BoxFit.cover,
                alignment: Alignment.center,
              ),

              Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: <Color>[
                      Colors.black.withOpacity(0.02),
                      Colors.black.withOpacity(0.00),
                      Colors.black.withOpacity(0.16),
                    ],
                  ),
                ),
              ),

              SafeArea(
                child: LayoutBuilder(
                  builder: (BuildContext context, BoxConstraints constraints) {
                    final double logoSize =
                    (constraints.maxWidth * 0.50).clamp(190.0, 340.0);

                    return Column(
                      children: <Widget>[
                        const Spacer(flex: 30),

                        Image.asset(
                          'assets/images/sport_loader_logo.png',
                          width: logoSize,
                          fit: BoxFit.contain,
                        ),

                        const Spacer(flex: 29),

                        Text(
                          'Loading',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: const Color(0xFFE4EAFF).withOpacity(0.94),
                            fontSize: 36,
                            height: 1.0,
                            fontWeight: FontWeight.w300,
                            letterSpacing: 0.6,
                          ),
                        ),

                        const SizedBox(height: 34),

                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 44),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(999),
                            child: Container(
                              height: 20,
                              decoration: BoxDecoration(
                                color:
                                const Color(0xFF252536).withOpacity(0.94),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: FractionallySizedBox(
                                  widthFactor: progress.clamp(0.0, 1.0),
                                  child: Container(
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(999),
                                      gradient: const LinearGradient(
                                        begin: Alignment.centerLeft,
                                        end: Alignment.centerRight,
                                        colors: <Color>[
                                          Color(0xFF8B6DFF),
                                          Color(0xFF2D55FF),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),

                        const Spacer(flex: 42),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}