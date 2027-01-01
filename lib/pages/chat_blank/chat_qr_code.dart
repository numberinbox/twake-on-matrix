import 'package:twake_chat/config/app_config.dart';
import 'package:twake_chat/generated/assets.gen.dart';
import 'package:twake_chat/utils/responsive/responsive_utils.dart';
import 'package:twake_chat/utils/url_launcher.dart';
import 'package:flutter/material.dart';
import 'package:pretty_qr_code/pretty_qr_code.dart';
import 'package:twake_chat/generated/l10n/app_localizations.dart';

class ChatQrCode extends StatefulWidget {
  const ChatQrCode({super.key});

  @override
  State<ChatQrCode> createState() => _ChatQrCodeState();
}

class _ChatQrCodeState extends State<ChatQrCode> {
  @protected
  late QrCode qrCode;

  @protected
  late QrImage qrImage;

  @protected
  late PrettyQrDecoration decoration;

  @override
  void initState() {
    super.initState();

    qrCode = QrCode.fromData(
      data: AppConfig.qrCodeDownloadUrl,
      errorCorrectLevel: QrErrorCorrectLevel.H,
    );

    qrImage = QrImage(qrCode);

    decoration = PrettyQrDecoration(
      image: PrettyQrDecorationImage(
        image: AssetImage(Assets.logoPng.path),
        position: PrettyQrDecorationImagePosition.embedded,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 36),
            child: TextButton(
              onPressed: () => UrlLauncher(
                context,
                url: AppConfig.qrCodeDownloadUrl,
              ).launchUrl(),
              child: Text(L10n.of(context)!.download),
            ),
          ),
          SizedBox(
            width: 200,
            height: 200,
            child: TweenAnimationBuilder<PrettyQrDecoration>(
              tween: PrettyQrDecorationTween(
                begin: decoration,
                end: decoration,
              ),
              curve: Curves.ease,
              duration: const Duration(milliseconds: 240),
              builder: (context, decoration, child) {
                return PrettyQrView(qrImage: qrImage, decoration: decoration);
              },
            ),
          ),
          Container(
            constraints: const BoxConstraints(
              maxWidth: ResponsiveUtils.bodyRadioWidth,
            ),
            padding: const EdgeInsets.only(top: 16, left: 24, right: 24),
            child: Text(
              L10n.of(context)!.scanQrCodeToJoin,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurface,
              ),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }
}
