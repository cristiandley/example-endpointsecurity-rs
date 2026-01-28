use endpoint_sec::{Client, Message};

fn main() {
    println!("Creating Endpoint Security client...");

    match Client::new(|_: &mut Client, _: Message| {}) {
        Ok(_) => println!("SUCCESS: Connected to Endpoint Security!"),
        Err(e) => println!("FAILED: {:?}", e),
    }

    // TODO: Implement event subscription and handling
    //
    // Example workflow:
    // 1. Subscribe to process events:
    //    client.subscribe(&[
    //        es_event_type_t::ES_EVENT_TYPE_NOTIFY_EXEC,
    //        es_event_type_t::ES_EVENT_TYPE_NOTIFY_FORK,
    //        es_event_type_t::ES_EVENT_TYPE_NOTIFY_EXIT,
    //    ]);
    //
    // 2. Handle events in the callback:
    //    fn handle_event(client: &mut Client, message: Message) {
    //        match message.event() {
    //            Some(Event::NotifyExec(exec)) => {
    //                let path = exec.target().executable().path();
    //                println!("[EXEC] {}", path.to_string_lossy());
    //            }
    //            _ => {}
    //        }
    //    }
    //
    // 3. Keep the client alive:
    //    loop { std::thread::sleep(std::time::Duration::from_secs(60)); }
}
