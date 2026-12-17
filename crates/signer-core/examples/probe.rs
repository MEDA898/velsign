use serde_json::json;
use signer_core::run;
fn main() -> Result<(), Box<dyn std::error::Error>> {
    let dir = std::env::args().nth(1).unwrap();
    std::env::set_current_dir(dir)?;
    let path = std::env::current_dir()?.join("test.ipa");
    let meta = run(&json!({"op":"project","path":path,"icon":"icon.png"}), "")?;
    assert_eq!(meta["bundle"], "org.test.Tiny");
    let mut req = json!({"op":"sign","path":path,"output":std::env::current_dir()?.join("result.ipa"),"cert":"test.p12","profile":"test.mobileprovision","bundle":"org.test.New"});
    assert!(run(&req, "wrong").is_err());
    req["bundle"] = json!("bad.id");
    assert!(run(&req, "local").is_err());
    req["bundle"] = json!("org.test.New");
    println!("{}", run(&req, "local")?);
    Ok(())
}
