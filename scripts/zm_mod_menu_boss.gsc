// FuzMenu extension: Boss Creator, copied from Phantom (zm_zz_devmenu_boss). Build a boss from any enemy
// the map has loaded: base, look, size, health, speed, 2 effects, name, highlight and powers (minions,
// teleport behind you, shockwave, lightning, meteors, heal, rage). 3 save slots (store "fuzboss").
// State on level / entity fields (Kronos GSC loses locals after calls and waits).
#using scripts\common\utility;
#using scripts\mp\zm\systems\agent_manager;
// zombie move speed (namespace_56fb43fc0b6ee43e), as zm_mod_menu
#using script_6c2f6a14fa53759e;
// outline (namespace_ba924364166f1600), as zm_mod_menu_forgex
#using script_7af4b8f37e520205;

#namespace zm_mod_menu_boss;

autoexec bc_init()
{
    if ( !utility::iszm() )
    {
        return;
    }
    level thread bc_wait_menu();
}

function bc_wait_menu()
{
    while ( !isdefined( level.zmm_add_page ) || !isdefined( level.zmm_insert_fn ) )
    {
        wait 0.05;
    }
    if ( !isdefined( level.zmm_ext ) )
    {
        level.zmm_ext = [];
    }
    if ( !isdefined( level.zmm_ext_on ) )
    {
        level.zmm_ext_on = [];
    }
    level.zmm_ext[ "bc" ] = &bc_run;
    level.zmm_ext_on[ "bc" ] = &bc_on;
    level.bc_bosses = [];
    level.bc_allprops = [];
    level.bc_names = strtok( "The Butcher|Gorefather|Aether King|Night Warden|Skull Reaper|Plague Lord|Iron Maw|The Harbinger|Void Titan|Doom Bringer", "|" );
    level.bc_hps = [ 5, 10, 25, 50, 100, 500 ];
    level.bc_speeds = strtok( "normal walk run sprint", " " );
    level.bc_hls = strtok( "red orange yellow green cyan blue purple off", " " );
    level.bc_pscales = [ 1, 1.5, 2, 3, 5, 0.5, 0.75 ];
    level.bc_fxp = strtok( "none|dark_flare_ball_effect|vfx_sat_gameplay_zm_weapons_fld_wf_wild_fire_ball_trail|lightning_strike|flash_freeze_shatter_fx|shadow_vortex_warp_air_fx|aether_energy_trail|chain_lightning_bolt", "|" );
    level.bc_abk = strtok( "min tp shock light met heal rage", " " );
    level.bc_abn = strtok( "Minions|Teleport behind you|Shockwave|Lightning|Meteors|Heal|Rage (below half health)", "|" );
    bc_default();

    [[ level.zmm_insert_fn ]]( "Zombies", [ [ "Boss Creator", 2, "BcMain" ] ], "Spawn a zombie" );
    level.bc_items = [];
    for ( level.bc_i = 0; level.bc_i < level.bc_abk.size; level.bc_i++ )
    {
        level.bc_items[ level.bc_i ] = [ level.bc_abn[ level.bc_i ], 11, "bc", level.bc_abk[ level.bc_i ] ];
    }
    level.bc_items[ level.bc_items.size ] = [ "Back", 1, "" ];
    [[ level.zmm_add_page ]]( "BcPow", "BOSS POWERS", level.bc_items );
    level.bc_items = [];
    for ( level.bc_i = 1; level.bc_i <= 3; level.bc_i++ )
    {
        level.bc_items[ level.bc_items.size ] = [ "Save to slot " + level.bc_i, 10, "bc", "save " + level.bc_i ];
        level.bc_items[ level.bc_items.size ] = [ "Load slot " + level.bc_i, 10, "bc", "load " + level.bc_i ];
        level.bc_items[ level.bc_items.size ] = [ "Spawn slot " + level.bc_i, 10, "bc", "spawnslot " + level.bc_i ];
    }
    level.bc_items[ level.bc_items.size ] = [ "Back", 1, "" ];
    [[ level.zmm_add_page ]]( "BcSlots", "BOSS SLOTS", level.bc_items );
    bc_lists();
    bc_page();
    level thread bc_sweep_loop();
}

function bc_default()
{
    level.bc = spawnstruct();
    level.bc.base = "";
    level.bc.model = "";
    level.bc.pscale = 0;
    level.bc.hp = 2;
    level.bc.speed = 3;
    level.bc.fx1 = "dark_flare_ball_effect";
    level.bc.fx2 = "none";
    level.bc.name = 0;
    level.bc.hl = 0;
    level.bc.ab = [];
    level.bc.ab[ "min" ] = 1;
    level.bc.ab[ "tp" ] = 1;
    level.bc.ab[ "shock" ] = 1;
    level.bc.ab[ "light" ] = 0;
    level.bc.ab[ "met" ] = 0;
    level.bc.ab[ "heal" ] = 0;
    level.bc.ab[ "rage" ] = 1;
}

// enemy types (game aitype table + AI alive now) and map props: the Base and Look pages
function bc_lists()
{
    level.bc_types = [];
    level.bc_seen = [];
    if ( isdefined( level.var_83048cc59a40c0af ) )
    {
        level.bc_k = getarraykeys( level.var_83048cc59a40c0af );
        for ( level.bc_i = 0; level.bc_i < level.bc_k.size; level.bc_i++ )
        {
            bc_add( 1, level.bc_k[ level.bc_i ] );
        }
    }
    level.bc_ai = getaiarray();
    for ( level.bc_i = 0; level.bc_i < level.bc_ai.size; level.bc_i++ )
    {
        if ( isdefined( level.bc_ai[ level.bc_i ] ) )
        {
            bc_add( 1, level.bc_ai[ level.bc_i ].var_ef88add57e25f858 );
        }
    }
    level.bc_props = [];
    level.bc_seen = [];
    level.bc_e = getentarray();
    for ( level.bc_i = 0; level.bc_i < level.bc_e.size && level.bc_props.size < 300; level.bc_i++ )
    {
        level.bc_x = level.bc_e[ level.bc_i ];
        if ( !isdefined( level.bc_x ) || !isdefined( level.bc_x.model ) || !isstring( level.bc_x.model ) || isplayer( level.bc_x ) || isalive( level.bc_x ) )
        {
            continue;
        }
        if ( level.bc_x.model == "tag_origin" || issubstr( level.bc_x.model, "*" ) )
        {
            continue;
        }
        bc_add( 2, level.bc_x.model );
    }
    level.bc_items = [ [ "Rescan enemies & props", 10, "bc", "rescan" ] ];
    for ( level.bc_i = 0; level.bc_i < level.bc_types.size; level.bc_i++ )
    {
        level.bc_items[ level.bc_items.size ] = [ level.bc_types[ level.bc_i ], 10, "bc", "base " + level.bc_i ];
    }
    level.bc_items[ level.bc_items.size ] = [ "Back", 1, "" ];
    [[ level.zmm_add_page ]]( "BcBase", "BASE ENEMY (" + level.bc_types.size + ")", level.bc_items );
    level.bc_items = [ [ "Its own body", 10, "bc", "model -1" ] ];
    for ( level.bc_i = 0; level.bc_i < level.bc_props.size; level.bc_i++ )
    {
        level.bc_items[ level.bc_items.size ] = [ level.bc_props[ level.bc_i ], 10, "bc", "model " + level.bc_i ];
    }
    level.bc_items[ level.bc_items.size ] = [ "Back", 1, "" ];
    [[ level.zmm_add_page ]]( "BcLook", "BOSS LOOK (" + level.bc_props.size + ")", level.bc_items );
}

function bc_add( which, s )
{
    if ( !isdefined( s ) || !isstring( s ) || s == "" || isdefined( level.bc_seen[ s ] ) )
    {
        return;
    }
    level.bc_seen[ s ] = 1;
    if ( which == 1 )
    {
        level.bc_types[ level.bc_types.size ] = s;
    }
    else
    {
        level.bc_props[ level.bc_props.size ] = s;
    }
}

// the main page, labels show the current settings (rebuilt after every change)
function bc_page()
{
    [[ level.zmm_add_page ]]( "BcMain", "BOSS CREATOR", [
        [ "Base: " + ( level.bc.base == "" ? "pick one" : bc_short( level.bc.base ) ), 2, "BcBase" ],
        [ "Look: " + ( level.bc.model == "" ? "its own body" : level.bc.model ), 2, "BcLook" ],
        [ "Size: x" + level.bc_pscales[ level.bc.pscale ], 10, "bc", "pscale" ],
        [ "Health: x" + level.bc_hps[ level.bc.hp ], 10, "bc", "hp" ],
        [ "Speed: " + level.bc_speeds[ level.bc.speed ], 10, "bc", "speed" ],
        [ "Effect 1: " + bc_fxlabel( level.bc.fx1 ), 10, "bc", "fx1" ],
        [ "Effect 2: " + bc_fxlabel( level.bc.fx2 ), 10, "bc", "fx2" ],
        [ "Name: " + level.bc_names[ level.bc.name ], 10, "bc", "name" ],
        [ "Highlight: " + level.bc_hls[ level.bc.hl ], 10, "bc", "hl" ],
        [ "Powers", 2, "BcPow" ],
        [ "Spawn boss", 10, "bc", "spawn" ],
        [ "Save / load (3 slots)", 2, "BcSlots" ],
        [ "Remove all bosses", 10, "bc", "kill" ],
        [ "Reset", 10, "bc", "reset" ],
        [ "Back", 1, "" ] ] );
}

function bc_short( t )
{
    level.bc_w = strtok( t, "_" );
    level.bc_s = "";
    for ( level.bc_j = 0; level.bc_j < level.bc_w.size; level.bc_j++ )
    {
        level.bc_wx = level.bc_w[ level.bc_j ];
        if ( level.bc_wx == "sat" || level.bc_wx == "spawner" || level.bc_wx == "zombie" || level.bc_wx == "zm" || level.bc_wx == "ob" )
        {
            continue;
        }
        level.bc_s = level.bc_s + ( level.bc_s == "" ? "" : " " ) + level.bc_wx;
    }
    return level.bc_s == "" ? "zombie" : level.bc_s;
}

function bc_fxlabel( f )
{
    if ( f == "none" )
    {
        return "none";
    }
    if ( issubstr( f, "fire" ) )
    {
        return "fire";
    }
    if ( issubstr( f, "lightning" ) )
    {
        return "lightning";
    }
    if ( issubstr( f, "freeze" ) )
    {
        return "frost";
    }
    if ( issubstr( f, "shadow" ) || issubstr( f, "dark" ) )
    {
        return "shadow";
    }
    if ( issubstr( f, "aether" ) )
    {
        return "aether";
    }
    return f;
}

// ---------------------------------------------------------------- menu actions

function bc_on( what )
{
    return level.bc.ab[ what ] == 1;
}

function bc_run( what )
{
    level.bc_a = strtok( what, " " );
    level.bc_v = level.bc_a.size > 1 ? level.bc_a[ 1 ] : "";
    level.bc_a = level.bc_a[ 0 ];
    if ( isdefined( level.bc.ab[ level.bc_a ] ) )
    {
        level.bc.ab[ level.bc_a ] = 1 - level.bc.ab[ level.bc_a ];
        for ( level.bc_i = 0; level.bc_i < level.bc_abk.size; level.bc_i++ )
        {
            if ( level.bc_abk[ level.bc_i ] == level.bc_a )
            {
                self [[ level.zmm_notify_fn ]]( level.bc_abn[ level.bc_i ], 1 );
            }
        }
        return;
    }
    level.bc_msg = "";
    if ( level.bc_a == "rescan" )
    {
        bc_lists();
        level.bc_msg = level.bc_types.size + " enemies, " + level.bc_props.size + " props";
    }
    else if ( level.bc_a == "base" )
    {
        level.bc.base = level.bc_types[ int( level.bc_v ) ];
        level.bc_msg = "Base: " + bc_short( level.bc.base );
    }
    else if ( level.bc_a == "model" )
    {
        level.bc.model = int( level.bc_v ) < 0 ? "" : level.bc_props[ int( level.bc_v ) ];
        level.bc_msg = "Look: " + ( level.bc.model == "" ? "its own body" : level.bc.model );
    }
    else if ( level.bc_a == "pscale" )
    {
        level.bc.pscale = ( level.bc.pscale + 1 ) % level.bc_pscales.size;
        // live on the prop bodies of bosses already out
        for ( level.bc_i = 0; level.bc_i < level.bc_bosses.size; level.bc_i++ )
        {
            if ( isdefined( level.bc_bosses[ level.bc_i ] ) && isdefined( level.bc_bosses[ level.bc_i ].bc_prop ) )
            {
                level.bc_bosses[ level.bc_i ].bc_prop setscale( level.bc_pscales[ level.bc.pscale ] );
            }
        }
        level.bc_msg = "Size x" + level.bc_pscales[ level.bc.pscale ];
    }
    else if ( level.bc_a == "hp" )
    {
        level.bc.hp = ( level.bc.hp + 1 ) % level.bc_hps.size;
        level.bc_msg = "Health x" + level.bc_hps[ level.bc.hp ];
    }
    else if ( level.bc_a == "speed" )
    {
        level.bc.speed = ( level.bc.speed + 1 ) % level.bc_speeds.size;
        level.bc_msg = "Speed " + level.bc_speeds[ level.bc.speed ];
    }
    else if ( level.bc_a == "fx1" || level.bc_a == "fx2" )
    {
        level.bc_cur = level.bc_a == "fx1" ? level.bc.fx1 : level.bc.fx2;
        level.bc_k = 0;
        for ( level.bc_i = 0; level.bc_i < level.bc_fxp.size; level.bc_i++ )
        {
            if ( level.bc_fxp[ level.bc_i ] == level.bc_cur )
            {
                level.bc_k = level.bc_i + 1;
                break;
            }
        }
        level.bc_cur = level.bc_fxp[ level.bc_k % level.bc_fxp.size ];
        if ( level.bc_a == "fx1" )
        {
            level.bc.fx1 = level.bc_cur;
        }
        else
        {
            level.bc.fx2 = level.bc_cur;
        }
        level.bc_msg = "Effect: " + bc_fxlabel( level.bc_cur );
    }
    else if ( level.bc_a == "name" )
    {
        level.bc.name = ( level.bc.name + 1 ) % level.bc_names.size;
        level.bc_msg = level.bc_names[ level.bc.name ];
    }
    else if ( level.bc_a == "hl" )
    {
        level.bc.hl = ( level.bc.hl + 1 ) % level.bc_hls.size;
        level.bc_msg = "Highlight " + level.bc_hls[ level.bc.hl ];
    }
    else if ( level.bc_a == "spawn" )
    {
        level.bc_msg = self bc_spawn();
    }
    else if ( level.bc_a == "kill" )
    {
        level.bc_msg = "Removed " + bc_kill_all() + " bosses";
    }
    else if ( level.bc_a == "reset" )
    {
        bc_default();
        level.bc_msg = "Boss creator reset";
    }
    else if ( level.bc_a == "save" )
    {
        nengine_store_load( "fuzboss", "boss" );
        nengine_store_set( "fuzboss", "slot" + level.bc_v, bc_pack() );
        nengine_store_save( "fuzboss", "boss" );
        level.bc_msg = "Saved to slot " + level.bc_v;
    }
    else if ( level.bc_a == "load" || level.bc_a == "spawnslot" )
    {
        nengine_store_load( "fuzboss", "boss" );
        level.bc_s = nengine_store_get( "fuzboss", "slot" + level.bc_v );
        if ( !isdefined( level.bc_s ) || !isstring( level.bc_s ) || strtok( level.bc_s, "|" ).size < 16 )
        {
            self [[ level.zmm_notify_fn ]]( "Slot " + level.bc_v + " is empty", 0 );
            return;
        }
        bc_unpack( level.bc_s );
        level.bc_msg = "Loaded " + level.bc_names[ level.bc.name ];
        if ( level.bc_a == "spawnslot" )
        {
            level.bc_msg = self bc_spawn();
        }
    }
    bc_page();
    self [[ level.zmm_notify_fn ]]( level.bc_msg, !issubstr( level.bc_msg, "^1" ) );
}

// base|model|pscale|hp|speed|fx1|fx2|name|hl|min|tp|shock|light|met|heal|rage
function bc_pack()
{
    level.bc_p = level.bc.base + "|" + ( level.bc.model == "" ? "none" : level.bc.model ) + "|" + level.bc.pscale + "|" + level.bc.hp + "|" + level.bc.speed + "|" + level.bc.fx1 + "|" + level.bc.fx2 + "|" + level.bc.name + "|" + level.bc.hl;
    for ( level.bc_i = 0; level.bc_i < level.bc_abk.size; level.bc_i++ )
    {
        level.bc_p = level.bc_p + "|" + level.bc.ab[ level.bc_abk[ level.bc_i ] ];
    }
    return level.bc_p;
}

function bc_unpack( s )
{
    level.bc_f = strtok( s, "|" );
    level.bc.base = level.bc_f[ 0 ];
    level.bc.model = level.bc_f[ 1 ] == "none" ? "" : level.bc_f[ 1 ];
    level.bc.pscale = int( level.bc_f[ 2 ] ) % level.bc_pscales.size;
    level.bc.hp = int( level.bc_f[ 3 ] ) % level.bc_hps.size;
    level.bc.speed = int( level.bc_f[ 4 ] ) % level.bc_speeds.size;
    level.bc.fx1 = level.bc_f[ 5 ];
    level.bc.fx2 = level.bc_f[ 6 ];
    level.bc.name = int( level.bc_f[ 7 ] ) % level.bc_names.size;
    level.bc.hl = int( level.bc_f[ 8 ] ) % level.bc_hls.size;
    for ( level.bc_i = 0; level.bc_i < level.bc_abk.size; level.bc_i++ )
    {
        level.bc.ab[ level.bc_abk[ level.bc_i ] ] = int( level.bc_f[ 9 + level.bc_i ] );
    }
}

// ---------------------------------------------------------------- the boss

function bc_fx( name, pos )
{
    if ( !isdefined( name ) || name == "none" )
    {
        return;
    }
    level.bc_tabs = [ level.var_d1e5f36ab9f106, level.var_3acf9fbc9cf0f7b5, level.var_7e2f6e5a16d8b454, level.var_788f1aed54176507, level.var_86a604cd1383c9e8 ];
    for ( level.bc_t = 0; level.bc_t < 5; level.bc_t++ )
    {
        if ( isdefined( level.bc_tabs[ level.bc_t ] ) && isdefined( level.bc_tabs[ level.bc_t ][ name ] ) )
        {
            playfx( level.bc_tabs[ level.bc_t ][ name ], pos );
            return;
        }
    }
}

// self = player: the boss 400 units in front, with the current settings
function bc_spawn()
{
    if ( level.bc.base == "" )
    {
        if ( level.bc_types.size == 0 )
        {
            return "^1No enemies loaded here yet";
        }
        level.bc.base = level.bc_types[ 0 ];
    }
    self.bc_ang = self getplayerangles();
    self.bc_pos = self.origin + anglestoforward( ( 0, self.bc_ang[ 1 ], 0 ) ) * 400;
    self.bc_ai = agent_manager::spawn_agent( level.bc.base, self.bc_pos, ( 0, self.bc_ang[ 1 ] + 180, 0 ), "axis" );
    if ( !isdefined( self.bc_ai ) || !isalive( self.bc_ai ) )
    {
        return "^1" + bc_short( level.bc.base ) + " can't spawn here";
    }
    self.bc_ai.zmm_spawned = 1;
    self.bc_ai.bc_name = level.bc_names[ level.bc.name ];
    self.bc_ai.bc_fx1 = level.bc.fx1;
    self.bc_ai.bc_fx2 = level.bc.fx2;
    self.bc_ai.bc_ab = [];
    for ( level.bc_i = 0; level.bc_i < level.bc_abk.size; level.bc_i++ )
    {
        self.bc_ai.bc_ab[ level.bc_abk[ level.bc_i ] ] = level.bc.ab[ level.bc_abk[ level.bc_i ] ];
    }
    self.bc_ai.bc_target = self;
    self.bc_ai.bc_rage = 0;
    if ( isdefined( self.bc_ai.maxhealth ) && self.bc_ai.maxhealth > 0 )
    {
        self.bc_ai.maxhealth = int( min( self.bc_ai.maxhealth * level.bc_hps[ level.bc.hp ], 2000000000 ) );
        self.bc_ai.health = self.bc_ai.maxhealth;
    }
    self.bc_ai.bc_maxhp = self.bc_ai.health;
    if ( level.bc.speed > 0 )
    {
        self.bc_ai namespace_56fb43fc0b6ee43e::function_a8ce00e0448cb6f0( level.bc_speeds[ level.bc.speed ], "fuz_boss", 100 );
    }
    if ( level.bc.model != "" )
    {
        // prop body: the enemy is hidden and the prop rides on it
        self.bc_ai.bc_prop = spawn( "script_model", self.bc_ai.origin );
        self.bc_ai.bc_prop setmodel( level.bc.model );
        self.bc_ai.bc_prop setscale( level.bc_pscales[ level.bc.pscale ] );
        self.bc_ai.bc_prop.angles = self.bc_ai.angles;
        self.bc_ai.bc_prop linkto( self.bc_ai );
        self.bc_ai hide();
        self.bc_ai.bc_prop.bc_owner = self.bc_ai;
        level.bc_allprops[ level.bc_allprops.size ] = self.bc_ai.bc_prop;
    }
    if ( level.bc_hls[ level.bc.hl ] != "off" )
    {
        self.bc_ai.bc_ol = isdefined( self.bc_ai.bc_prop ) ? self.bc_ai.bc_prop : self.bc_ai;
        namespace_ba924364166f1600::function_a274c8bc03853643( self.bc_ai.bc_ol, self, "outline_nodepth_" + level.bc_hls[ level.bc.hl ], "level_script" );
    }
    level.bc_bosses[ level.bc_bosses.size ] = self.bc_ai;
    self.bc_ai thread bc_life();
    return "^1" + self.bc_ai.bc_name + "^7 has appeared!";
}

// self = boss: effects, health bar, powers until it dies
function bc_life()
{
    self.bc_t = 0;
    self.bc_last = self.origin;
    while ( isdefined( self ) && isalive( self ) )
    {
        self bc_tick();
        self.bc_last = self.origin;
        wait 0.5;
    }
    setdvar( @"zmm_hud", "" );
    if ( isdefined( self ) )
    {
        bc_fx( "shatterblast_explosion_effect_100", self.bc_last );
    }
}

// prop bodies whose boss is dead or deleted (a deleted boss ends its own thread)
function bc_sweep_loop()
{
    while ( true )
    {
        wait 2;
        level.bc_keep = [];
        for ( level.bc_si = 0; level.bc_si < level.bc_allprops.size; level.bc_si++ )
        {
            level.bc_sp = level.bc_allprops[ level.bc_si ];
            if ( !isdefined( level.bc_sp ) )
            {
                continue;
            }
            if ( isdefined( level.bc_sp.bc_owner ) && isalive( level.bc_sp.bc_owner ) )
            {
                level.bc_keep[ level.bc_keep.size ] = level.bc_sp;
            }
            else
            {
                level.bc_sp delete();
            }
        }
        level.bc_allprops = level.bc_keep;
    }
}

function bc_tick()
{
    self.bc_t++;
    if ( self.bc_t % 2 == 0 )
    {
        bc_fx( self.bc_fx1, self.origin + ( 0, 0, 40 ) );
        bc_fx( self.bc_fx2, self.origin + ( 0, 0, 70 ) );
    }
    // health line at the top of the screen (the menu's HUD line)
    self.bc_pct = 100;
    if ( isdefined( self.bc_maxhp ) && self.bc_maxhp > 0 && isdefined( self.health ) )
    {
        self.bc_pct = int( self.health * 100 / self.bc_maxhp );
    }
    setdvar( @"zmm_hud", self.bc_name + "  " + self.bc_pct + "%" );
    // rage below half health: sprint + powers twice as often
    if ( self.bc_ab[ "rage" ] == 1 && self.bc_rage == 0 && self.bc_pct < 50 )
    {
        self.bc_rage = 1;
        self namespace_56fb43fc0b6ee43e::function_a8ce00e0448cb6f0( "sprint", "fuz_boss", 100 );
        bc_fx( "shatterblast_explosion_effect_100", self.origin );
        earthquake( 0.3, 1, self.origin, 1500 );
        iprintlnbold( "^1" + self.bc_name + " is ENRAGED!" );
    }
    if ( self.bc_t % ( self.bc_rage ? 6 : 12 ) == 0 )
    {
        self bc_power();
    }
}

// self = boss: one random power that is on
function bc_power()
{
    self.bc_list = [];
    for ( self.bc_i = 0; self.bc_i < 6; self.bc_i++ )
    {
        if ( self.bc_ab[ level.bc_abk[ self.bc_i ] ] == 1 )
        {
            self.bc_list[ self.bc_list.size ] = level.bc_abk[ self.bc_i ];
        }
    }
    self.bc_p = self.bc_target;
    if ( self.bc_list.size == 0 || !isdefined( self.bc_p ) || !isalive( self.bc_p ) )
    {
        return;
    }
    self.bc_pick = self.bc_list[ randomint( self.bc_list.size ) ];
    if ( self.bc_pick == "min" )
    {
        self bc_minions();
    }
    else if ( self.bc_pick == "tp" )
    {
        // appears right behind you
        bc_fx( "aether_shroud_teleport", self.origin + ( 0, 0, 30 ) );
        self.bc_pa = self.bc_p getplayerangles();
        self forceteleport( self.bc_p.origin - anglestoforward( ( 0, self.bc_pa[ 1 ], 0 ) ) * 150, ( 0, self.bc_pa[ 1 ], 0 ) );
        bc_fx( "aether_shroud_teleport", self.origin + ( 0, 0, 30 ) );
    }
    else if ( self.bc_pick == "shock" )
    {
        bc_fx( "shatterblast_explosion_effect_100", self.origin );
        earthquake( 0.4, 0.8, self.origin, 900 );
        if ( distance( self.origin, self.bc_p.origin ) < 350 )
        {
            self.bc_p setvelocity( vectornormalize( self.bc_p.origin - self.origin ) * 600 + ( 0, 0, 380 ) );
            self.bc_p dodamage( 30, self.origin );
        }
    }
    else if ( self.bc_pick == "light" || self.bc_pick == "met" )
    {
        self.bc_p thread bc_strike( self.bc_p.origin, self.bc_pick );
    }
    else if ( self.bc_pick == "heal" )
    {
        self.health = int( min( self.bc_maxhp, self.health + self.bc_maxhp * 0.08 ) );
        bc_fx( "aether_energy_trail", self.origin + ( 0, 0, 50 ) );
    }
}

// self = player: a strike lands where you stood 1 s ago (move!)
function bc_strike( pos, kind )
{
    self.bc_sp = pos;
    self.bc_sk = kind;
    bc_fx( "dark_flare_impact_effect", self.bc_sp );
    wait 1;
    if ( !isdefined( self ) )
    {
        return;
    }
    bc_fx( self.bc_sk == "light" ? "lightning_strike" : "vfx_sat_gameplay_zm_weapons_fld_wf_wild_fire_ball_explo", self.bc_sp );
    earthquake( 0.25, 0.5, self.bc_sp, 600 );
    if ( isalive( self ) && distance( self.origin, self.bc_sp ) < 150 )
    {
        self dodamage( 40, self.bc_sp );
    }
}

// self = boss: 3 helpers of a normal enemy type around it
function bc_minions()
{
    level.bc_mp = "";
    for ( level.bc_mi = 0; level.bc_mi < level.bc_types.size; level.bc_mi++ )
    {
        if ( issubstr( level.bc_types[ level.bc_mi ], "base" ) && !issubstr( level.bc_types[ level.bc_mi ], "boss" ) )
        {
            level.bc_mp = level.bc_types[ level.bc_mi ];
            break;
        }
    }
    if ( level.bc_mp == "" )
    {
        level.bc_mp = level.bc.base;
    }
    bc_fx( "shadow_vortex_warp_air_fx", self.origin + ( 0, 0, 40 ) );
    for ( level.bc_mi = 0; level.bc_mi < 3; level.bc_mi++ )
    {
        level.bc_m = agent_manager::spawn_agent( level.bc_mp, self.origin + anglestoforward( ( 0, level.bc_mi * 120, 0 ) ) * 120, ( 0, 0, 0 ), "axis" );
        if ( isdefined( level.bc_m ) )
        {
            level.bc_m.zmm_spawned = 1;
        }
    }
}

function bc_kill_all()
{
    level.bc_n = 0;
    for ( level.bc_i = 0; level.bc_i < level.bc_bosses.size; level.bc_i++ )
    {
        level.bc_b = level.bc_bosses[ level.bc_i ];
        if ( isdefined( level.bc_b ) && isalive( level.bc_b ) )
        {
            level.bc_b kill();
            level.bc_n++;
        }
    }
    level.bc_bosses = [];
    setdvar( @"zmm_hud", "" );
    return level.bc_n;
}
