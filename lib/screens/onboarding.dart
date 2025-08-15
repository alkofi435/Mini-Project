// onboarding.dart
import 'package:flutter/material.dart';
import 'package:smooth_page_indicator/smooth_page_indicator.dart';

class OnboardingScreen extends StatefulWidget {
  final VoidCallback onOnboardingComplete;

  const OnboardingScreen({super.key, required this.onOnboardingComplete});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _controller = PageController();
  bool onLastPage = false;

  final List<Map<String, String>> pages = [
    {
      "title": "Welcome to HandsOn.",
      "description":
          "Whether you are representing your organisation or just looking to volunteer, HandsOn is for you.",
      "image": "assets/onboarding1.png"
    },
    {
      "title": "Make lasting impact.",
      "description":
          "Your skills support nonprofits on the frontlines solving critical community issues. Build your resume while directly supporting the causes you care about.",
      "image": "assets/onboarding2.png"
    },
    {
      "title": "Connections that make a difference",
      "description":
          "Find and sign up for volunteer events or post your own events for people to join the causes you care about.",
      "image": "assets/onboarding3.png"
    },
    {
      "title": "Be part of something bigger",
      "description":
          "A community awaits you. Sign up or log in to start making a difference today.",
      "image": "assets/onboarding4.png"
    },
  ];

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final isLandscape = size.width > size.height;
    final isTablet = size.width > 600;

    return Scaffold(
      backgroundColor: const Color(0xFFFDFEFF),
      body: SafeArea(
        child: Column(
          children: [
            // Main content - PageView
            Expanded(
              child: PageView.builder(
                controller: _controller,
                itemCount: pages.length,
                onPageChanged: (index) {
                  setState(() {
                    onLastPage = index == pages.length - 1;
                  });
                },
                itemBuilder: (context, index) {
                  return isLandscape && isTablet
                      ? buildLandscapePage(pages[index])
                      : buildPortraitPage(pages[index]);
                },
              ),
            ),

            // Bottom controls
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SmoothPageIndicator(
                    controller: _controller,
                    count: pages.length,
                    effect: WormEffect(
                      dotColor: Colors.grey.shade400,
                      activeDotColor: const Color(0xFF57CC99),
                      dotHeight: 8,
                      dotWidth: 8,
                      spacing: 12,
                    ),
                  ),
                  const SizedBox(height: 16),
                  onLastPage
                      ? buildPrimaryButton(
                          "Continue", widget.onOnboardingComplete)
                      : Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            TextButton(
                              onPressed: () => _controller.nextPage(
                                duration: const Duration(milliseconds: 500),
                                curve: Curves.easeInOut,
                              ),
                              child: const Text(
                                "Next",
                                style: TextStyle(
                                    fontWeight: FontWeight.w600, fontSize: 16),
                              ),
                            ),
                            TextButton(
                              onPressed: widget.onOnboardingComplete,
                              child: const Text(
                                "Skip",
                                style: TextStyle(
                                    fontWeight: FontWeight.w600, fontSize: 16),
                              ),
                            ),
                          ],
                        ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget buildPortraitPage(Map<String, String> page) {
    return Column(
      children: [
        Expanded(
          flex: 5,
          child: Container(
            width: double.infinity,
            color: const Color(0xFFFDFEFF),
            padding: const EdgeInsets.all(16),
            child: Image.asset(
              page["image"]!,
              fit: BoxFit.contain,
            ),
          ),
        ),
        Expanded(
          flex: 5,
          child: Container(
            width: double.infinity,
            color: const Color(0xFFF1F8F6),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  page["title"]!,
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'GT Ultra',
                    color: Color(0xFF22577A),
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: SingleChildScrollView(
                    child: Text(
                      page["description"]!,
                      style: const TextStyle(
                        fontSize: 16,
                        color: Colors.black87,
                        height: 1.4,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget buildLandscapePage(Map<String, String> page) {
    return Row(
      children: [
        Expanded(
          flex: 5,
          child: Container(
            color: const Color(0xFFFDFEFF),
            padding: const EdgeInsets.all(16),
            child: Center(
              child: Image.asset(
                page["image"]!,
                fit: BoxFit.contain,
              ),
            ),
          ),
        ),
        Expanded(
          flex: 5,
          child: Container(
            color: const Color(0xFFF1F8F6),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  page["title"]!,
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'GT Ultra',
                    color: Color(0xFF22577A),
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: SingleChildScrollView(
                    child: Text(
                      page["description"]!,
                      style: const TextStyle(
                        fontSize: 16,
                        color: Colors.black87,
                        height: 1.4,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget buildPrimaryButton(String text, VoidCallback onPressed) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF57CC99),
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 14),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          elevation: 2,
        ),
        onPressed: onPressed,
        child: Text(text),
      ),
    );
  }
}
