use hbb_common::{anyhow::Context, bail, ResultType};
use serde_derive::{Deserialize, Serialize};
#[cfg(windows)]
use std::{io::Read, time::Duration};

#[derive(Debug, Deserialize, Serialize)]
pub(crate) struct Release {
    schema_version: u32,
    app: String,
    pub version: String,
    platform: String,
    arch: String,
    url: String,
    size: u64,
    sha256: String,
}

fn version_parts(version: &str) -> ResultType<[u32; 3]> {
    let parts = version.split('.').collect::<Vec<_>>();
    if parts.len() != 3
        || parts.iter().any(|part| {
            part.is_empty()
                || !part.bytes().all(|c| c.is_ascii_digit())
                || (part.len() > 1 && part.starts_with('0'))
        })
    {
        bail!("Invalid stable update version: {version}");
    }
    Ok([parts[0].parse()?, parts[1].parse()?, parts[2].parse()?])
}

fn https_url(value: &str) -> ResultType<url::Url> {
    let url = url::Url::parse(value)?;
    if url.scheme() != "https"
        || url.host_str().is_none()
        || !url.username().is_empty()
        || url.password().is_some()
        || url.fragment().is_some()
    {
        bail!("Update URL must use HTTPS without credentials or fragment");
    }
    Ok(url)
}

fn parse_release(bytes: &[u8], metadata_url: &str, arch: &str) -> ResultType<Release> {
    let release: Release = serde_json::from_slice(bytes).context("Invalid update JSON")?;
    let metadata_url = https_url(metadata_url)?;
    let download_url = https_url(&release.url)?;
    version_parts(&release.version)?;
    if release.schema_version != 1
        || release.app != "dolphindesk"
        || release.platform != "windows"
        || release.arch != arch
        || download_url.origin() != metadata_url.origin()
        || !download_url.path().ends_with("/dolphindesk.exe")
        || release.size == 0
        || release.size > 512 * 1024 * 1024
        || release.sha256.len() != 64
        || !release.sha256.bytes().all(|c| c.is_ascii_hexdigit())
    {
        bail!("Update metadata does not match this DolphinDesk installation");
    }
    Ok(release)
}

fn require_current(release: &Release, current: &str) -> ResultType<()> {
    if version_parts(&release.version)? > version_parts(current)? {
        bail!(
            "DolphinDesk {} is required. Update before using remote support.",
            release.version
        );
    }
    Ok(())
}

#[cfg(windows)]
pub(crate) fn enabled() -> bool {
    crate::get_app_name() == "DolphinDesk"
}

#[cfg(windows)]
pub(crate) fn metadata_url() -> &'static str {
    option_env!("DOLPHINDESK_UPDATE_URL").unwrap_or("https://dolphindesk.ir/last-version")
}

#[cfg(windows)]
const MAX_METADATA_BYTES: usize = 64 * 1024;

#[cfg(windows)]
fn fetch_release() -> ResultType<Release> {
    https_url(metadata_url())?;
    let client = reqwest::blocking::Client::builder()
        .use_native_tls()
        .https_only(true)
        .redirect(reqwest::redirect::Policy::none())
        .timeout(Duration::from_secs(20))
        .build()?;
    let response = client
        .get(metadata_url())
        .header("Cache-Control", "no-cache")
        .send()?;
    if response.status() != reqwest::StatusCode::OK {
        bail!("Update server returned HTTP {}", response.status());
    }
    let mut bytes = Vec::new();
    response
        .take((MAX_METADATA_BYTES + 1) as u64)
        .read_to_end(&mut bytes)?;
    if bytes.len() > MAX_METADATA_BYTES {
        bail!("Update metadata is too large");
    }
    parse_release(&bytes, metadata_url(), std::env::consts::ARCH)
}

#[cfg(windows)]
pub(crate) fn release_status() -> String {
    match fetch_release() {
        Ok(release) => {
            serde_json::json!({"metadata_url": metadata_url(), "release": release}).to_string()
        }
        Err(error) => serde_json::json!({"error": error.to_string()}).to_string(),
    }
}

#[cfg(windows)]
pub(crate) async fn ensure_current() -> ResultType<()> {
    if !enabled() {
        return Ok(());
    }
    https_url(metadata_url())?;
    let client = reqwest::Client::builder()
        .use_native_tls()
        .https_only(true)
        .redirect(reqwest::redirect::Policy::none())
        .timeout(Duration::from_secs(20))
        .build()?;
    let mut response = client
        .get(metadata_url())
        .header("Cache-Control", "no-cache")
        .send()
        .await?;
    if response.status() != reqwest::StatusCode::OK {
        bail!("Update server returned HTTP {}", response.status());
    }
    let mut bytes = Vec::new();
    while let Some(chunk) = response.chunk().await? {
        if bytes.len() + chunk.len() > MAX_METADATA_BYTES {
            bail!("Update metadata is too large");
        }
        bytes.extend_from_slice(&chunk);
    }
    let release = parse_release(&bytes, metadata_url(), std::env::consts::ARCH)?;
    require_current(&release, crate::VERSION)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn release(version: &str) -> Vec<u8> {
        serde_json::json!({
            "schema_version": 1, "app": "dolphindesk", "version": version,
            "platform": "windows", "arch": "x86_64",
            "url": "https://dolphindesk.ir/downloads/windows/1.5.2/dolphindesk.exe",
            "size": 28000000, "sha256": "a".repeat(64)
        })
        .to_string()
        .into_bytes()
    }

    #[test]
    fn outdated_version_cannot_start_remote_support() {
        let release = parse_release(
            &release("1.5.2"),
            "https://dolphindesk.ir/last-version",
            "x86_64",
        )
        .unwrap();
        assert!(require_current(&release, "1.5.1").is_err());
    }

    #[test]
    fn current_or_newer_version_can_start_remote_support() {
        let release = parse_release(
            &release("1.5.2"),
            "https://dolphindesk.ir/last-version",
            "x86_64",
        )
        .unwrap();
        assert!(require_current(&release, "1.5.2").is_ok());
        assert!(require_current(&release, "1.6.0").is_ok());
    }

    #[test]
    fn malformed_response_cannot_authorize_remote_support() {
        for bytes in [
            b"<html>Not found</html>".to_vec(),
            release("latest"),
            b"{}".to_vec(),
        ] {
            assert!(
                parse_release(&bytes, "https://dolphindesk.ir/last-version", "x86_64").is_err()
            );
        }
    }
}
