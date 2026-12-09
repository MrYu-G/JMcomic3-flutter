import 'package:material_ui/material_ui.dart';
import 'package:jmcomic3/l10n/app_localizations.dart';

class FloatingSearchBarScreen extends StatefulWidget {
  final FloatingSearchBarController controller;
  final Widget child;
  final ValueChanged<String>? onSubmitted;
  final String? hint;
  final bool showCursor;
  final bool autocorrect;
  final Widget? panel;

  const FloatingSearchBarScreen({
    required this.controller,
    required this.child,
    this.hint,
    this.showCursor = true,
    this.autocorrect = true,
    this.onSubmitted,
    this.panel,
    Key? key,
  }) : super(key: key);

  @override
  State<StatefulWidget> createState() => _FloatingSearchBarScreenState();
}

class _FloatingSearchBarScreenState extends State<FloatingSearchBarScreen>
    with SingleTickerProviderStateMixin {
  final _node = FocusNode();
  late final TextEditingController _textEditingController =
      TextEditingController();
  late final AnimationController _animationController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
  );
  late final Animation<double> _in = CurvedAnimation(
    parent: _animationController,
    curve: Curves.easeOutCubic,
    reverseCurve: Curves.easeInCubic,
  );

  @override
  void initState() {
    widget.controller._state = this;
    _animationController.addStatusListener(_onAnimationStatus);
    super.initState();
  }

  void _onAnimationStatus(AnimationStatus status) {
    // Add the overlay as opening starts and remove it after closing, including
    // when the controller is used without a search-history rebuild.
    setState(() {});
  }

  @override
  void didUpdateWidget(covariant FloatingSearchBarScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller._state = null;
      widget.controller._state = this;
    }
  }

  @override
  void dispose() {
    widget.controller._state = null;
    _node.dispose();
    _textEditingController.dispose();
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          widget.child,
          if (!_animationController.isDismissed) ...[
            _buildBackdrop(),
            _buildSearchBar(),
            _buildOnPop(),
          ],
        ],
      ),
    );
  }

  Widget _buildOnPop() {
    return PopScope(
      canPop: _animationController.isDismissed,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_animationController.isDismissed) {
          _hideSearchBar();
        }
      },
      child: const SizedBox.shrink(),
    );
  }

  Widget _buildBackdrop() {
    return AnimatedBuilder(
      animation: _in,
      builder: (BuildContext context, Widget? child) {
        if (_in.value <= 0) {
          return const SizedBox.shrink();
        }
        return Positioned.fill(
          child: GestureDetector(
            onTap: _hideSearchBar,
            child: ColoredBox(
              color: Colors.black.withValues(alpha: .36 * _in.value),
            ),
          ),
        );
      },
    );
  }

  Widget _buildSearchBar() {
    final mq = MediaQuery.of(context);
    final statusBarHeight = mq.padding.top;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final surfaceCard = theme.brightness == Brightness.dark
        ? scheme.surfaceContainerLow
        : scheme.surfaceContainerLowest;
    final desktop = mq.size.width >= 840;
    return AnimatedBuilder(
      animation: _in,
      builder: (BuildContext context, Widget? child) {
        final t = _in.value;
        return SafeArea(
          top: false,
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: desktop ? 760 : 840),
              child: Opacity(
                opacity: t.clamp(0.0, 1.0),
                child: Transform.translate(
                  offset: Offset(0, (1 - t) * -18),
                  child: Padding(
                    padding: EdgeInsets.only(
                      top: statusBarHeight + (desktop ? 10 : 4),
                    ),
                    child: Column(
                      children: [
                        _SearchBarContainer(
                          surface: surfaceCard,
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              IconButton(
                                tooltip: MaterialLocalizations.of(context)
                                    .backButtonTooltip,
                                onPressed: _hideSearchBar,
                                icon: const Icon(Icons.arrow_back),
                              ),
                              Expanded(child: _buildTextField()),
                              const SizedBox(width: 12),
                            ],
                          ),
                        ),
                        if (widget.panel != null)
                          Expanded(
                            child: Container(
                              margin: const EdgeInsets.fromLTRB(10, 6, 10, 14),
                              decoration: BoxDecoration(
                                border: Border.all(
                                  color: scheme.outlineVariant.withValues(
                                    alpha: .85,
                                  ),
                                ),
                                color: surfaceCard,
                                borderRadius: BorderRadius.circular(16),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: widget.panel,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildTextField() {
    return TextField(
      controller: _textEditingController,
      showCursor: widget.showCursor,
      scrollPadding: EdgeInsets.zero,
      scrollPhysics: const NeverScrollableScrollPhysics(),
      focusNode: _node,
      maxLines: 1,
      autofocus: false,
      autocorrect: widget.autocorrect,
      textInputAction: TextInputAction.search,
      onSubmitted: widget.onSubmitted,
      decoration: InputDecoration(
        isDense: true,
        hintText: widget.hint ?? context.l10n.tr("搜索", en: "Search"),
        contentPadding: EdgeInsets.zero,
        border: InputBorder.none,
        errorBorder: InputBorder.none,
        enabledBorder: InputBorder.none,
        focusedBorder: InputBorder.none,
        disabledBorder: InputBorder.none,
        focusedErrorBorder: InputBorder.none,
        filled: false,
        fillColor: Colors.transparent,
      ),
    );
  }

  void _displayFloatingSearchBar({String? modifyInput}) {
    if (modifyInput != null) {
      _textEditingController.text = modifyInput;
    }
    _node.requestFocus();
    _animationController.forward();
  }

  void _hideSearchBar() {
    _node.unfocus();
    _animationController.reverse();
  }
}

class _SearchBarContainer extends StatelessWidget {
  final Widget child;
  final Color surface;

  const _SearchBarContainer({
    Key? key,
    required this.child,
    required this.surface,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      constraints: const BoxConstraints(minHeight: 52),
      padding: const EdgeInsets.symmetric(vertical: 2),
      decoration: BoxDecoration(
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: .85)),
        color: surface,
        borderRadius: BorderRadius.circular(14),
      ),
      child: child,
    );
  }
}

class FloatingSearchBarController {
  _FloatingSearchBarScreenState? _state;

  void hide() => _state?._hideSearchBar();

  void display({String? modifyInput}) =>
      _state?._displayFloatingSearchBar(modifyInput: modifyInput);
}
