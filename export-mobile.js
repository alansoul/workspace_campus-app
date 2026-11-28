// Save inside campus_mobile/export-mobile.js and run: node export-mobile.js
const fs = require('fs');
const path = require('path');

const ROOT_DIR = __dirname;
const OUTPUT_FILE = path.join(ROOT_DIR, 'campus_mobile_clean_export.txt');
const MAX_FILE_BYTES = 150 * 1024; // Skip files larger than 150 KB (e.g., giant SVGs/docs)

// Folders to skip completely
const IGNORE_DIRS = new Set([
  '.git',
  '.dart_tool',
  'build',
  '.gradle',
  '.idea',
  '.vscode',
  'Pods',
  '.symlinks',
  'ephemeral',
  '.cxx',
  'coverage',
  'node_modules',
  'assets', // binary images/fonts; keep metadata in pubspec.yaml
]);

// Specific filenames to skip (secrets, lockfiles, old exports, generated maps)
const IGNORE_FILES = new Set([
  'pubspec.lock',
  'Podfile.lock',
  'export-mobile.js',
  'flutter_export.js',
  'campus_mobile_export.txt',
  'campus_mobile_clean_export.txt',
  'FILE_MAP.md',
  'codebase-clean.md',
  'flutter_export.txt',
  'google-services.json',
  'GoogleService-Info.plist',
]);

// Generated suffixes & secret/binary extensions to skip
const IGNORE_FILE_SUFFIXES = [
  '.g.dart',
  '.freezed.dart',
  '.gr.dart',
  '.mocks.dart',
  '.env',
  '.env.local',
  '.jks',
  '.keystore',
];

const ALLOWED_EXTS = new Set([
  '.dart',
  '.yaml',
  '.yml',
  '.xml',
  '.gradle',
  '.kts',
  '.properties',
  '.kt',
  '.java',
  '.plist',
  '.swift',
  '.md',
  '.json',
]);

function shouldSkipFile(name) {
  const lower = name.toLowerCase();
  if (IGNORE_FILES.has(name)) return true;
  if (lower.startsWith('.env')) return true;
  if (IGNORE_FILE_SUFFIXES.some((suffix) => lower.endsWith(suffix))) return true;
  const ext = path.extname(lower);
  if (!ALLOWED_EXTS.has(ext) && name !== 'README.md') return true;
  return false;
}

const treeLines = ['================ CAMPUS_MOBILE STRUCTURE ================\n', '📁 campus_mobile'];
const codeChunks = ['\n\n================ SOURCE & CONFIG CODE ================\n'];
let fileCount = 0;

function scan(dir, indent = '  ') {
  let entries;
  try {
    entries = fs.readdirSync(dir, { withFileTypes: true });
  } catch {
    return;
  }

  entries.sort((a, b) => {
    if (a.isDirectory() !== b.isDirectory()) return a.isDirectory() ? -1 : 1;
    return a.name.localeCompare(b.name);
  });

  for (const entry of entries) {
    const fullPath = path.join(dir, entry.name);
    if (entry.isDirectory()) {
      if (IGNORE_DIRS.has(entry.name)) continue;
      // Only include relevant top-level / platform folders to keep size clean
      const rel = path.relative(ROOT_DIR, fullPath).replace(/\\/g, '/');
      if (
        rel.startsWith('android/app/src/main/res/mipmap') ||
        rel.startsWith('ios/Runner/Assets.xcassets') ||
        rel.startsWith('macos/Runner/Assets.xcassets') ||
        rel === 'docs'
      ) {
        continue;
      }
      treeLines.push(`${indent}📁 ${entry.name}`);
      scan(fullPath, indent + '  ');
    } else if (entry.isFile()) {
      if (shouldSkipFile(entry.name)) continue;
      let stat;
      try {
        stat = fs.statSync(fullPath);
      } catch {
        continue;
      }
      if (stat.size > MAX_FILE_BYTES) {
        console.log(`[skip >150KB] ${path.relative(ROOT_DIR, fullPath)}`);
        continue;
      }

      const relPath = path.relative(ROOT_DIR, fullPath).replace(/\\/g, '/');
      treeLines.push(`${indent}📄 ${entry.name}`);
      const content = fs.readFileSync(fullPath, 'utf8');
      codeChunks.push(
        `\n${'='.repeat(80)}\nFILE: ${relPath}\n${'='.repeat(80)}\n${content}\n`,
      );
      fileCount += 1;
    }
  }
}

scan(ROOT_DIR);
const output = treeLines.join('\n') + '\n' + codeChunks.join('');
fs.writeFileSync(OUTPUT_FILE, output, 'utf8');

console.log(`✅ Exported ${fileCount} clean files to: ${OUTPUT_FILE}`);
console.log(`📊 Size: ${output.length.toLocaleString()} chars (~${Math.round(output.length / 4).toLocaleString()} tokens)`);