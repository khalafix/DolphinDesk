pub fn can_update() -> bool {
    let app_exe = format!("{}.exe", crate::get_app_name().to_lowercase());
    crate::updater::has_no_active_conns()
        && super::super::get_pids_of_process_with_first_arg(&app_exe, "--cm").is_empty()
}

pub fn apply(value: &str) -> String {
    fn apply_verified(value: &str) -> hbb_common::ResultType<()> {
        if crate::get_app_name() != "DolphinDesk" || !super::is_installed() || !can_update() {
            hbb_common::bail!("DolphinDesk cannot update while a connection is open");
        }
        let (file, sha256, size): (String, String, u64) = serde_json::from_str(value)?;
        super::update_to_verified(&file, &sha256, size)
    }
    match apply_verified(value) {
        Ok(()) => String::new(),
        Err(error) => error.to_string(),
    }
}
