module sui_tamagotchi::game {
    use std::string::{Self, String};
    use sui::url::{Self, Url};
    use sui::coin::{Self, Coin};
    use sui::sui::SUI;
    use sui::clock::{Self, Clock};
    use sui::event;
    use sui::balance::{Self, Balance}; 
    use sui::object::{Self, UID, ID};
    use sui::transfer;
    use sui::tx_context::{Self, TxContext};
    use sui::dynamic_object_field as dof; 
    
    // --- GIÁ MỚI SIÊU RẺ CHO TESTNET ---
    const EGG_PRICE: u64 = 200_000_000;    // 0.2 SUI
    const EVOLVE_PRICE: u64 = 100_000_000; // 0.1 SUI
    const REROLL_PRICE: u64 = 50_000_000;  // 0.05 SUI
    const GAME_PRICE: u64 = 50_000_000;    // 0.05 SUI
    const MAX_LEVEL: u64 = 10;

    const ROCK: u64 = 0;
    const PAPER: u64 = 1;
    const SCISSORS: u64 = 2;

    public struct GameBank has key { id: UID, balance: Balance<SUI> }
    public struct Market has key { id: UID }
    public struct Listing has key, store { id: UID, seller: address, price: u64 }

    public struct Pet has key, store {
        id: UID,
        name: String,
        species: u64, 
        level: u64, 
        hunger: u64, happiness: u64,
        rarity: String, image_url: Url,
        is_evolved: bool,
    }

    public struct PetBorn has copy, drop { pet_id: ID, owner: address, rarity: String, species_name: String }
    public struct PetSold has copy, drop { pet_id: ID, owner: address, price: u64 } 
    public struct EvolveResult has copy, drop { pet_id: ID, success: bool, new_level: u64, msg: String }
    public struct GameResult has copy, drop { owner: address, is_win: bool, player_choice: u64, machine_choice: u64 }
    public struct ItemListed has copy, drop { pet_id: ID, seller: address, price: u64 }
    public struct ItemBought has copy, drop { pet_id: ID, buyer: address, price: u64 }
    public struct ItemDelisted has copy, drop { pet_id: ID, seller: address }

    fun init(ctx: &mut TxContext) {
        let bank = GameBank { id: object::new(ctx), balance: balance::zero() };
        transfer::share_object(bank); 
        let market = Market { id: object::new(ctx) };
        transfer::share_object(market);
    }

    public entry fun deposit(bank: &mut GameBank, payment: Coin<SUI>, _ctx: &mut TxContext) {
        bank.balance.join(payment.into_balance());
    }

    fun get_species_info(species: u64, is_adult: bool): (vector<u8>, vector<u8>) {
        if (species == 1) { if (is_adult) { return (b"Dai Tuong Cho", b"https://img.icons8.com/color/96/dog.png") } else { return (b"Cho Con", b"https://img.icons8.com/fluency/96/puppy.png") } };
        if (species == 2) { if (is_adult) { return (b"Hoang Thuong Meo", b"https://img.icons8.com/color/96/cat.png") } else { return (b"Meo Con", b"https://img.icons8.com/fluency/96/kitten.png") } };
        if (species == 3) { if (is_adult) { return (b"Ga Chien Binh", b"https://img.icons8.com/color/96/rooster.png") } else { return (b"Ga Con", b"https://img.icons8.com/fluency/96/chick.png") } };
        if (species == 4) { if (is_adult) { return (b"Gau Khong Lo", b"https://img.icons8.com/color/96/bear.png") } else { return (b"Gau Con", b"https://img.icons8.com/fluency/96/teddy-bear.png") } };
        if (species == 5) { if (is_adult) { return (b"Vua Su Tu", b"https://img.icons8.com/color/96/lion.png") } else { return (b"Su Tu Nho", b"https://img.icons8.com/fluency/96/lion.png") } };
        if (species == 6) { if (is_adult) { return (b"Hung Than Dai Duong", b"https://img.icons8.com/color/96/shark.png") } else { return (b"Ca Map Con", b"https://img.icons8.com/fluency/96/shark.png") } };
        if (species == 7) { if (is_adult) { return (b"Hac Long", b"https://img.icons8.com/color/96/dragon.png") } else { return (b"Rong Con", b"https://img.icons8.com/fluency/96/dragon.png") } };
        if (species == 8) { if (is_adult) { return (b"Phuong Hoang Lua", b"https://img.icons8.com/color/96/phoenix.png") } else { return (b"Chim Non", b"https://img.icons8.com/fluency/96/phoenix.png") } };
        if (species == 9) { if (is_adult) { return (b"Thanh Ky Lan", b"https://img.icons8.com/color/96/unicorn.png") } else { return (b"Ky Lan Con", b"https://img.icons8.com/fluency/96/unicorn.png") } };
        return (b"Unknown", b"")
    }

    public entry fun mint_free(clock: &Clock, ctx: &mut TxContext) { create_pet(clock, false, ctx); }
    public entry fun buy_egg(bank: &mut GameBank, payment: Coin<SUI>, clock: &Clock, ctx: &mut TxContext) {
        assert!(payment.value() >= EGG_PRICE, 0);
        bank.balance.join(payment.into_balance());
        create_pet(clock, true, ctx);
    }

    fun create_pet(clock: &Clock, is_premium: bool, ctx: &mut TxContext) {
        let sender = ctx.sender();
        let now = clock.timestamp_ms();
        let random = now % 100;
        let sub = (now / 10) % 3;
        let rarity; let species;
        if (is_premium) {
            if (random < 30) { rarity = b"LEGENDARY"; species = 7 + sub; } else if (random < 70) { rarity = b"RARE"; species = 4 + sub; } else { rarity = b"COMMON"; species = 1 + sub; }
        } else {
            if (random < 5) { rarity = b"LEGENDARY"; species = 7 + sub; } else if (random < 20) { rarity = b"RARE"; species = 4 + sub; } else { rarity = b"COMMON"; species = 1 + sub; }
        };
        let (name, img) = get_species_info(species, false);
        let pet = Pet {
            id: object::new(ctx), name: string::utf8(name), species: species, level: 0, 
            hunger: 100, happiness: 0, rarity: string::utf8(rarity), image_url: url::new_unsafe_from_bytes(img),
            is_evolved: false,
        };
        event::emit(PetBorn { pet_id: object::id(&pet), owner: sender, rarity: pet.rarity, species_name: pet.name });
        transfer::transfer(pet, sender);
    }

    public entry fun feed(pet: &mut Pet, _clock: &Clock) { pet.hunger = 0; }
    public entry fun play(pet: &mut Pet, _clock: &Clock) { pet.happiness = 100; }

    public entry fun evolve(bank: &mut GameBank, pet: &mut Pet, payment: Coin<SUI>, clock: &Clock, ctx: &mut TxContext) {
        assert!(pet.level < MAX_LEVEL, 888); 
        assert!(pet.hunger == 0, 101); assert!(pet.happiness == 100, 102); 
        assert!(payment.value() >= EVOLVE_PRICE, 0);
        bank.balance.join(payment.into_balance());

        let decrease = pet.level * 7;
        let rate = if (decrease < 80) { 80 - decrease } else { 5 };
        let random = clock.timestamp_ms() % 100;
        let is_success = random < rate;
        let msg_str;

        if (is_success) {
            pet.level = pet.level + 1;
            msg_str = string::utf8(b"THANH CONG! LEN CAP!");
            if (pet.level == 1) {
                let (new_name, new_img) = get_species_info(pet.species, true);
                pet.name = string::utf8(new_name);
                pet.image_url = url::new_unsafe_from_bytes(new_img);
                pet.is_evolved = true;
            };
        } else {
            msg_str = string::utf8(b"THAT BAI! GIAM 1 CAP");
            if (pet.level > 0) { pet.level = pet.level - 1; };
        };
        pet.hunger = 100; pet.happiness = 0; 
        event::emit(EvolveResult { pet_id: object::id(pet), success: is_success, new_level: pet.level, msg: msg_str });
        let _ = ctx;
    }

    public entry fun reroll_pet(bank: &mut GameBank, pet: &mut Pet, payment: Coin<SUI>, clock: &Clock, ctx: &mut TxContext) {
        assert!(payment.value() >= REROLL_PRICE, 0);
        bank.balance.join(payment.into_balance());
        let now = clock.timestamp_ms();
        let sub = (now / 10) % 3; let base;
        if (pet.species <= 3) { base = 1; } else if (pet.species <= 6) { base = 4; } else { base = 7; };
        let mut new_s = base + sub; if (new_s == pet.species) { new_s = base + ((sub + 1) % 3); };
        pet.species = new_s;
        let (new_name, new_img) = get_species_info(pet.species, pet.level >= 1);
        pet.name = string::utf8(new_name); pet.image_url = url::new_unsafe_from_bytes(new_img);
        let _ = ctx;
    }

    public entry fun sell_pet(bank: &mut GameBank, pet: Pet, ctx: &mut TxContext) {
        let sender = ctx.sender();
        let mut price = 10_000_000; 
        if (pet.rarity == string::utf8(b"RARE")) { price = 50_000_000; };    
        if (pet.rarity == string::utf8(b"LEGENDARY")) { price = 150_000_000; }; 
        let mut i = 0; while (i < pet.level) { price = price + (price / 2); i = i + 1; };
        assert!(bank.balance.value() >= price, 404); 
        let payout = coin::take(&mut bank.balance, price, ctx);
        transfer::public_transfer(payout, sender);
        let pet_id = object::id(&pet);
        let Pet { id, name: _, species: _, level: _, hunger: _, happiness: _, rarity: _, image_url: _, is_evolved: _ } = pet;
        object::delete(id);
        event::emit(PetSold { pet_id: pet_id, owner: sender, price });
    }

    public entry fun play_minigame(bank: &mut GameBank, user_choice: u64, payment: Coin<SUI>, clock: &Clock, ctx: &mut TxContext) {
        assert!(payment.value() >= GAME_PRICE, 0);
        assert!(user_choice <= 2, 400); 
        bank.balance.join(payment.into_balance());
        let machine_choice = (clock.timestamp_ms() % 3);
        let mut is_win = false;
        if (user_choice == 0 && machine_choice == 2) { is_win = true; } 
        else if (user_choice == 1 && machine_choice == 0) { is_win = true; } 
        else if (user_choice == 2 && machine_choice == 1) { is_win = true; }; 
        if (is_win) { create_pet(clock, true, ctx); };
        event::emit(GameResult { owner: ctx.sender(), is_win, player_choice: user_choice, machine_choice });
    }

    public entry fun list_pet(market: &mut Market, pet: Pet, price: u64, ctx: &mut TxContext) {
        let pet_id = object::id(&pet);
        let seller = ctx.sender();
        let mut listing = Listing { id: object::new(ctx), seller, price };
        do_add_pet_to_listing(&mut listing, pet);
        dof::add(&mut market.id, pet_id, listing);
        event::emit(ItemListed { pet_id, seller, price });
    }
    fun do_add_pet_to_listing(listing: &mut Listing, pet: Pet) { dof::add(&mut listing.id, true, pet); }

    public entry fun delist_pet(market: &mut Market, pet_id: ID, ctx: &mut TxContext) {
        let listing = dof::remove<ID, Listing>(&mut market.id, pet_id);
        let Listing { id, seller, price: _ } = listing;
        let mut id = id;
        assert!(ctx.sender() == seller, 403); 
        let pet = dof::remove<bool, Pet>(&mut id, true);
        object::delete(id); 
        transfer::public_transfer(pet, seller);
        event::emit(ItemDelisted { pet_id, seller });
    }

    public entry fun buy_pet(market: &mut Market, pet_id: ID, payment: Coin<SUI>, ctx: &mut TxContext) {
        let listing = dof::remove<ID, Listing>(&mut market.id, pet_id);
        let Listing { id, seller, price } = listing;
        let mut id = id;
        assert!(payment.value() >= price, 400);
        let pet = dof::remove<bool, Pet>(&mut id, true);
        object::delete(id);
        transfer::public_transfer(payment, seller);
        transfer::public_transfer(pet, ctx.sender());
        event::emit(ItemBought { pet_id, buyer: ctx.sender(), price });
    }
}