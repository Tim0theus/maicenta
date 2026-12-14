/**
 * Newest MAICENTA release, read from the GitHub API once per build.
 *
 * The site is static, so download links are resolved at build time. GitHub's
 * `/releases/latest` excludes pre-releases, which is why this reads the
 * release list and takes the newest published entry, beta or not. When the
 * API cannot be reached, `null` is returned and the pages fall back to the
 * release list, so a GitHub outage never breaks a deploy. Installed apps keep
 * themselves current through the in-app update, so a link that lags one
 * release behind until the next deploy still leads to a working version.
 */
import { site } from '../config';

export interface ReleaseAsset {
  name: string;
  url: string;
  sizeBytes: number;
}

export interface ReleaseInfo {
  tag: string;
  /** Tag without the leading `v`, e.g. `0.1.0-beta.2`. */
  version: string;
  prerelease: boolean;
  publishedAt: Date;
  /** Release page with notes and every file. */
  url: string;
  windowsSetup?: ReleaseAsset;
  windowsPortable?: ReleaseAsset;
  macos?: ReleaseAsset;
  linux?: ReleaseAsset;
  checksums?: ReleaseAsset;
}

interface GitHubAsset {
  name: string;
  browser_download_url: string;
  size: number;
}

interface GitHubRelease {
  tag_name: string;
  html_url: string;
  draft: boolean;
  prerelease: boolean;
  published_at: string | null;
  assets: GitHubAsset[];
}

const REPOSITORY = new URL(site.github).pathname.replace(/^\/|\/$/g, '');

function pick(assets: GitHubAsset[], pattern: RegExp): ReleaseAsset | undefined {
  const asset = assets.find((candidate) => pattern.test(candidate.name));
  return asset
    ? { name: asset.name, url: asset.browser_download_url, sizeBytes: asset.size }
    : undefined;
}

async function fetchLatestRelease(): Promise<ReleaseInfo | null> {
  const headers: Record<string, string> = {
    Accept: 'application/vnd.github+json',
    'User-Agent': 'maicenta-website-build',
    'X-GitHub-Api-Version': '2022-11-28',
  };
  const token = process.env.GITHUB_TOKEN;
  if (token) headers.Authorization = `Bearer ${token}`;

  try {
    const response = await fetch(
      `https://api.github.com/repos/${REPOSITORY}/releases?per_page=10`,
      { headers, signal: AbortSignal.timeout(15_000) },
    );
    if (!response.ok) {
      console.warn(`[latestRelease] GitHub answered ${response.status}; using the release list.`);
      return null;
    }
    const releases = (await response.json()) as GitHubRelease[];
    const latest = releases.find((release) => !release.draft && release.published_at);
    if (!latest) return null;
    return {
      tag: latest.tag_name,
      version: latest.tag_name.replace(/^v/, ''),
      prerelease: latest.prerelease,
      publishedAt: new Date(latest.published_at as string),
      url: latest.html_url,
      windowsSetup: pick(latest.assets, /-windows-x64-Setup\.exe$/i),
      windowsPortable: pick(latest.assets, /-windows-x64-portable\.zip$/i),
      macos: pick(latest.assets, /-macos\.dmg$/i),
      linux: pick(latest.assets, /-linux-x64\.AppImage$/i),
      checksums: pick(latest.assets, /^SHA256SUMS\.txt$/i),
    };
  } catch (error) {
    console.warn(`[latestRelease] ${String(error)}; using the release list.`);
    return null;
  }
}

let cached: Promise<ReleaseInfo | null> | undefined;

/** Fetches once per build and shares the result between all pages. */
export function latestRelease(): Promise<ReleaseInfo | null> {
  cached ??= fetchLatestRelease();
  return cached;
}

export function formatSize(bytes: number, locale: string): string {
  return `${new Intl.NumberFormat(locale, { maximumFractionDigits: 0 }).format(bytes / 1_048_576)} MB`;
}
