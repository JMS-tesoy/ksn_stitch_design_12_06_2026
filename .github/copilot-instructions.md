# Copilot Instructions - Land Finder App

## Project Structure & Development
- Source code is in lib/. Do not read build/, .dart_tool/, or platform folders (android/, ios/, web/, macos/, windows/, linux/) unless the task requires it.
- Don't open generated files (*.g.dart, *.freezed.dart) unless the task explicitly requires inspecting them. If you must open one, state the reason before reading it.

## Mermaid Diagrams
When the user asks to create, edit, or visualize a diagram, follow the
instructions in `.github/instructions/mermaid.instructions.md`.

## Flutter & Dart Agent Rules
Adhere to the following practices from the Flutter and Dart teams:

### Code Organization
- Follow Clean Architecture with feature-based organization in `lib/features/`
- Use `lib/core/` for shared business logic and base classes
- Use `lib/shared/` for reusable widgets and UI components
- Centralize routing in `lib/app/`
- Keep feature code layered into `data`, `domain`, and `presentation`
- Keep one feature's domain entities, repositories, use cases, and UI
  implementation together under `lib/features/<feature>/`
- Do not move feature-specific code into the global `lib/core/` or
  `lib/shared/` directories

### State Management
- Use `ChangeNotifier` controllers for presentation state unless a focused
  refactor intentionally introduces a different state-management solution
- Controllers may coordinate repositories and use cases and expose immutable
  or read-only state to widgets
- Widgets must not call services or repositories directly
- Separate loading, success, and error state where an operation needs those
  states
- Use `setState()` only for purely local, ephemeral widget state
- Dispose streams, subscriptions, animation controllers, and text controllers
  in `dispose()`

### Flutter Best Practices
- Use const constructors whenever possible for performance
- Prefer composition over inheritance
- Use immutable widgets and data classes
- Implement proper state management using the existing project conventions
- Keep widgets focused and single-responsibility
- Break complex widgets into small, reusable widgets
- Use `Theme.of(context)` for colors and text styles instead of hardcoding
  presentation values
- Use constants for repeated strings and values
- Use `ListView.builder` or `SliverList.builder` for long lists

### Dart Best Practices
- Follow Dart naming conventions: PascalCase for classes, camelCase for variables/functions, snake_case for files
- Use null-safety and avoid the `!` operator unless safety is guaranteed
- Avoid `print()` - use `dart:developer` log() or the logging package
- Use pattern matching and primary constructors where applicable
- Use explicit type annotations on public APIs
- Document complex logic and public APIs with `///` comments
- Wrap async and network failures in appropriate repository or service error
  handling and surface user-friendly errors in the presentation layer

### Dependency and Data Rules
- Define repositories behind abstract interfaces so implementations can be
  replaced or mocked
- Services access external or platform sources and must not contain UI logic
- Repositories own data access, caching, retry, and refresh behavior
- Repositories return domain entities rather than exposing data sources or
  DTOs directly to controllers
- Avoid cross-repository dependencies inside data implementations
- Provide dependencies through constructors or dependency injection; do not
  instantiate concrete repositories inside controllers or widgets

### Code Quality
- Run `flutter analyze` before commits
- Keep lines to 80 characters or fewer
- Use `dart run build_runner build --delete-conflicting-outputs` for code generation
- Test all changes with `flutter test`
- Format code with `dart format .`

### Testing
- Place tests in `test/`, mirroring the structure under `lib/features/`
- Test repositories with mocked services and use cases with mocked repositories
- Test widgets and controllers against mocked dependencies
- Cover loading, success, and error states and relevant edge cases
- Keep reusable fakes and mocks in `test/` or a clearly named shared test
  helper directory

### Git & Commits
- Follow Conventional Commits: feat:, chore:, refactor:, sync:, document:
- Use present tense ("add" not "added", "refactor" not "refactored")
- Keep commits atomic and focused
