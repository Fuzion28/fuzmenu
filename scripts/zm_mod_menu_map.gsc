// FuzMenu extension: Map Builder "zombies map" mode and Map scan, copied from Phantom (zm_zmap + mapscan).
// Zombies map: start point, zombie spawners, play area corners, zombies kept inside the area.
// Own store "fuzmap" so Phantom's "zmap" never runs twice. State on level fields (Kronos loses locals).
#using scripts\common\utility;

#namespace zm_mod_menu_map;

autoexec mb_init()
{
    if ( !utility::iszm() )
    {
        return;
    }
    level thread mb_wait_menu();
}

function mb_wait_menu()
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
    level.zmm_ext[ "mb" ] = &mb_run;
    level.zmm_ext_on[ "mb" ] = &mb_on;
    level.zmm_ext[ "ms" ] = &ms_run;
    mb_load();

    [[ level.zmm_insert_fn ]]( "Forge", [
        [ "Zombies map (Map Builder)", 2, "MbMain" ],
        [ "Map scan (everything on this map)", 2, "MsMain" ] ] );
    [[ level.zmm_add_page ]]( "MbMain", "ZOMBIES MAP", [
        [ "Zombies map mode", 11, "mb", "active" ],
        [ "Set map start here", 10, "mb", "start" ],
        [ "Add zombie spawner here", 10, "mb", "spawner" ],
        [ "Clear zombie spawners", 10, "mb", "spclear" ],
        [ "Play area: corner 1 here", 10, "mb", "area1" ],
        [ "Play area: corner 2 here", 10, "mb", "area2" ],
        [ "Clear play area", 10, "mb", "areaclear" ],
        [ "Keep everyone inside the area", 11, "mb", "keep" ],
        [ "Back", 1, "" ] ] );
    ms_build();
    level thread mb_loop();
}

// ---------------------------------------------------------------- settings

function mb_load()
{
    nengine_store_load( "fuzmap", "settings" );
    level.mb_active = mb_int( "active", 0 );
    level.mb_keep = mb_int( "keep_in", 1 );
    level.mb_start = mb_vec( mb_str( "start" ) );
    level.mb_sp = [];
    level.mb_parts = strtok( mb_str( "spawners" ), ";" );
    for ( level.mb_i = 0; level.mb_i < level.mb_parts.size && level.mb_i < 64; level.mb_i++ )
    {
        level.mb_v = mb_vec( level.mb_parts[ level.mb_i ] );
        if ( isdefined( level.mb_v ) )
        {
            level.mb_sp[ level.mb_sp.size ] = level.mb_v;
        }
    }
    level.mb_has_area = 0;
    level.mb_a = strtok( mb_str( "area" ), " " );
    if ( level.mb_a.size >= 6 )
    {
        level.mb_has_area = 1;
        level.mb_lo = ( float( level.mb_a[ 0 ] ), float( level.mb_a[ 1 ] ), float( level.mb_a[ 2 ] ) );
        level.mb_hi = ( float( level.mb_a[ 3 ] ), float( level.mb_a[ 4 ] ), float( level.mb_a[ 5 ] ) );
    }
}

function mb_save()
{
    nengine_store_set( "fuzmap", "active", level.mb_active );
    nengine_store_set( "fuzmap", "keep_in", level.mb_keep );
    nengine_store_set( "fuzmap", "start", isdefined( level.mb_start ) ? mb_text( level.mb_start ) : "" );
    level.mb_s = "";
    for ( level.mb_i = 0; level.mb_i < level.mb_sp.size; level.mb_i++ )
    {
        level.mb_s = level.mb_s + ( level.mb_i > 0 ? ";" : "" ) + mb_text( level.mb_sp[ level.mb_i ] );
    }
    nengine_store_set( "fuzmap", "spawners", level.mb_s );
    nengine_store_set( "fuzmap", "area", level.mb_has_area ? mb_text( level.mb_lo ) + " " + mb_text( level.mb_hi ) : "" );
    nengine_store_save( "fuzmap", "settings" );
}

function mb_str( key )
{
    level.mb_g = nengine_store_get( "fuzmap", key );
    if ( !isdefined( level.mb_g ) || !isstring( level.mb_g ) )
    {
        return "";
    }
    return level.mb_g;
}

function mb_int( key, fallback )
{
    level.mb_g = nengine_store_get( "fuzmap", key );
    if ( !isdefined( level.mb_g ) || ( isstring( level.mb_g ) && level.mb_g == "" ) )
    {
        return fallback;
    }
    return int( level.mb_g );
}

function mb_vec( s )
{
    level.mb_w = strtok( s, " " );
    if ( level.mb_w.size < 3 )
    {
        return undefined;
    }
    return ( float( level.mb_w[ 0 ] ), float( level.mb_w[ 1 ] ), float( level.mb_w[ 2 ] ) );
}

function mb_text( v )
{
    return int( v[ 0 ] ) + " " + int( v[ 1 ] ) + " " + int( v[ 2 ] );
}

// ---------------------------------------------------------------- menu actions

function mb_on( what )
{
    if ( what == "active" )
    {
        return level.mb_active == 1;
    }
    return level.mb_keep == 1;
}

function mb_run( what )
{
    if ( what == "active" )
    {
        level.mb_active = 1 - level.mb_active;
        mb_save();
        if ( level.mb_active == 1 && isdefined( level.mb_start ) )
        {
            self setorigin( level.mb_start + ( 0, 0, 8 ) );
        }
        self iprintln( "Zombies map " + ( level.mb_active == 1 ? "ON - " + level.mb_sp.size + " zombie spawners" : "OFF" ) );
        return;
    }
    if ( what == "keep" )
    {
        level.mb_keep = 1 - level.mb_keep;
        mb_save();
        self [[ level.zmm_notify_fn ]]( level.mb_keep == 1 ? "Zombies kept inside" : "Zombies may leave", 1 );
        return;
    }
    if ( what == "start" )
    {
        level.mb_start = self.origin;
        self iprintln( "Map start set here" );
    }
    else if ( what == "spawner" )
    {
        if ( level.mb_sp.size >= 64 )
        {
            self [[ level.zmm_notify_fn ]]( "64 spawners max", 0 );
            return;
        }
        level.mb_sp[ level.mb_sp.size ] = self.origin;
        self iprintln( "Zombie spawner added (" + level.mb_sp.size + " total)" );
    }
    else if ( what == "spclear" )
    {
        level.mb_sp = [];
        self iprintln( "Zombie spawners cleared" );
    }
    else if ( what == "area1" )
    {
        level.mb_c1 = self.origin;
        self iprintln( "Corner 1 set - go to the opposite corner" );
        return;
    }
    else if ( what == "area2" )
    {
        if ( !isdefined( level.mb_c1 ) )
        {
            self [[ level.zmm_notify_fn ]]( "Set corner 1 first", 0 );
            return;
        }
        level.mb_c2 = self.origin;
        level.mb_lo = ( min( level.mb_c1[ 0 ], level.mb_c2[ 0 ] ), min( level.mb_c1[ 1 ], level.mb_c2[ 1 ] ), min( level.mb_c1[ 2 ], level.mb_c2[ 2 ] ) - 100 );
        level.mb_hi = ( max( level.mb_c1[ 0 ], level.mb_c2[ 0 ] ), max( level.mb_c1[ 1 ], level.mb_c2[ 1 ] ), max( level.mb_c1[ 2 ], level.mb_c2[ 2 ] ) + 400 );
        level.mb_has_area = 1;
        self iprintln( "Play area set" );
    }
    else if ( what == "areaclear" )
    {
        level.mb_has_area = 0;
        self iprintln( "Play area cleared" );
    }
    mb_save();
}

// ---------------------------------------------------------------- runtime (Phantom zm_zmap)

function mb_loop()
{
    while ( true )
    {
        level mb_tick();
        wait 0.5;
    }
}

function mb_tick()
{
    if ( level.mb_active != 1 )
    {
        return;
    }
    if ( level.mb_keep == 1 && level.mb_has_area == 1 && isdefined( level.mb_start ) )
    {
        level.mb_pl = level.players;
        for ( level.mb_j = 0; level.mb_j < level.mb_pl.size; level.mb_j++ )
        {
            level.mb_p = level.mb_pl[ level.mb_j ];
            if ( isdefined( level.mb_p ) && isalive( level.mb_p ) && !mb_inside( level.mb_p.origin, 64 ) )
            {
                level.mb_p setorigin( level.mb_start + ( 0, 0, 8 ) );
            }
        }
    }
    if ( level.mb_sp.size == 0 )
    {
        return;
    }
    level.mb_ais = getaiarray();
    for ( level.mb_j = 0; level.mb_j < level.mb_ais.size; level.mb_j++ )
    {
        mb_ai( level.mb_ais[ level.mb_j ] );
    }
}

function mb_inside( pos, extra )
{
    if ( level.mb_has_area != 1 )
    {
        return 1;
    }
    if ( pos[ 0 ] < level.mb_lo[ 0 ] - extra || pos[ 0 ] > level.mb_hi[ 0 ] + extra || pos[ 1 ] < level.mb_lo[ 1 ] - extra || pos[ 1 ] > level.mb_hi[ 1 ] + extra )
    {
        return 0;
    }
    if ( pos[ 2 ] < level.mb_lo[ 2 ] - extra - 200 || pos[ 2 ] > level.mb_hi[ 2 ] + extra + 200 )
    {
        return 0;
    }
    return 1;
}

// map bosses stay where the fight puts them: protected AI, or an aitype from the Boss spawn page
function mb_is_boss( ai )
{
    if ( istrue( ai.b_ignore_cleanup ) || istrue( ai.magic_bullet_shield ) )
    {
        return 1;
    }
    level.mb_at = ai.var_ef88add57e25f858;
    if ( !isdefined( level.mb_at ) || !isstring( level.mb_at ) )
    {
        return 0;
    }
    foreach ( w in [ "phobos", "triton", "neptune", "uranus", "galileo", "aeon", "virgil", "boss" ] )
    {
        if ( issubstr( level.mb_at, w ) )
        {
            return 1;
        }
    }
    return 0;
}

// every new zombie goes to one of your spawners; with Keep inside, strays are sent back too
function mb_ai( ai )
{
    if ( !isdefined( ai ) || !isalive( ai ) || istrue( ai.zmm_spawned ) || mb_is_boss( ai ) )
    {
        return;
    }
    if ( istrue( ai.mb_done ) && ( level.mb_keep != 1 || mb_inside( ai.origin, 256 ) ) )
    {
        return;
    }
    ai.mb_done = 1;
    level.mb_to = level.mb_sp[ randomint( level.mb_sp.size ) ];
    ai forceteleport( level.mb_to + ( randomfloatrange( -24, 24 ), randomfloatrange( -24, 24 ), 8 ), ( 0, randomint( 360 ), 0 ) );
}

// ---------------------------------------------------------------- map scan (Phantom "mapscan")

function ms_run( what )
{
    if ( what == "scan" )
    {
        ms_build();
        self iprintln( "Map scan: " + level.ms_types.size + " enemy types, " + level.ms_props.size + " props, " + level.ms_fx.size + " effects" );
        return;
    }
    level.ms_w = strtok( what, " " );
    if ( level.ms_w[ 0 ] == "prop" )
    {
        level.ms_pos = self.origin + anglestoforward( ( 0, self getplayerangles()[ 1 ], 0 ) ) * 120;
        level.ms_e = spawn( "script_model", level.ms_pos );
        level.ms_e setmodel( level.ms_props[ int( level.ms_w[ 1 ] ) ] );
        self iprintln( "Spawned " + level.ms_props[ int( level.ms_w[ 1 ] ) ] );
    }
    else if ( level.ms_w[ 0 ] == "fx" )
    {
        level.ms_pos = self.origin + anglestoforward( ( 0, self getplayerangles()[ 1 ], 0 ) ) * 150 + ( 0, 0, 40 );
        playfx( level.ms_fxid[ int( level.ms_w[ 1 ] ) ], level.ms_pos );
        self iprintln( "Effect " + level.ms_fx[ int( level.ms_w[ 1 ] ) ] );
    }
}

function ms_build()
{
    // enemy types: the game's aitype table plus every AI alive now (Phantom zm_dm_autodetect)
    level.ms_types = [];
    level.ms_seen = [];
    if ( isdefined( level.var_83048cc59a40c0af ) )
    {
        level.ms_k = getarraykeys( level.var_83048cc59a40c0af );
        for ( level.ms_i = 0; level.ms_i < level.ms_k.size; level.ms_i++ )
        {
            ms_add( "t", level.ms_k[ level.ms_i ] );
        }
    }
    level.ms_ai = getaiarray();
    for ( level.ms_i = 0; level.ms_i < level.ms_ai.size; level.ms_i++ )
    {
        if ( isdefined( level.ms_ai[ level.ms_i ] ) )
        {
            ms_add( "t", level.ms_ai[ level.ms_i ].var_ef88add57e25f858 );
        }
    }
    // map props: every model an entity uses (Phantom zm_dm_props_scan)
    level.ms_props = [];
    level.ms_seen = [];
    level.ms_e = getentarray();
    for ( level.ms_i = 0; level.ms_i < level.ms_e.size && level.ms_props.size < 300; level.ms_i++ )
    {
        level.ms_x = level.ms_e[ level.ms_i ];
        if ( !isdefined( level.ms_x ) || !isdefined( level.ms_x.model ) || !isstring( level.ms_x.model ) || isplayer( level.ms_x ) || isalive( level.ms_x ) )
        {
            continue;
        }
        if ( level.ms_x.model == "tag_origin" || issubstr( level.ms_x.model, "*" ) )
        {
            continue;
        }
        ms_add( "p", level.ms_x.model );
    }
    // effects: the game's fx tables (Phantom zm_dmz_fx_names)
    level.ms_fx = [];
    level.ms_fxid = [];
    level.ms_seen = [];
    level.ms_tabs = [ level.var_d1e5f36ab9f106, level.var_3acf9fbc9cf0f7b5, level.var_7e2f6e5a16d8b454, level.var_788f1aed54176507, level.var_86a604cd1383c9e8 ];
    for ( level.ms_t = 0; level.ms_t < 5; level.ms_t++ )
    {
        if ( !isdefined( level.ms_tabs[ level.ms_t ] ) )
        {
            continue;
        }
        level.ms_k = getarraykeys( level.ms_tabs[ level.ms_t ] );
        for ( level.ms_i = 0; level.ms_i < level.ms_k.size && level.ms_fx.size < 300; level.ms_i++ )
        {
            level.ms_n = level.ms_k[ level.ms_i ];
            if ( isstring( level.ms_n ) && ms_add( "f", level.ms_n ) )
            {
                level.ms_fxid[ level.ms_fx.size - 1 ] = level.ms_tabs[ level.ms_t ][ level.ms_n ];
            }
        }
    }

    level.ms_items = [];
    for ( level.ms_i = 0; level.ms_i < level.ms_types.size; level.ms_i++ )
    {
        level.ms_items[ level.ms_items.size ] = [ level.ms_types[ level.ms_i ], 9, "spawn_ai", level.ms_types[ level.ms_i ] ];
    }
    ms_page( "MsTypes", "ENEMY TYPES (" + level.ms_types.size + ")" );
    for ( level.ms_i = 0; level.ms_i < level.ms_props.size; level.ms_i++ )
    {
        level.ms_items[ level.ms_items.size ] = [ level.ms_props[ level.ms_i ], 10, "ms", "prop " + level.ms_i ];
    }
    ms_page( "MsProps", "MAP PROPS (" + level.ms_props.size + ")" );
    for ( level.ms_i = 0; level.ms_i < level.ms_fx.size; level.ms_i++ )
    {
        level.ms_items[ level.ms_items.size ] = [ level.ms_fx[ level.ms_i ], 10, "ms", "fx " + level.ms_i ];
    }
    ms_page( "MsFx", "EFFECTS (" + level.ms_fx.size + ")" );

    [[ level.zmm_add_page ]]( "MsMain", "MAP SCAN", [
        [ "Map: " + level.script, 10, "ms", "none" ],
        [ "Enemy types: " + level.ms_types.size, 2, "MsTypes" ],
        [ "Map props: " + level.ms_props.size, 2, "MsProps" ],
        [ "Effects: " + level.ms_fx.size, 2, "MsFx" ],
        [ "Locations", 9, "map_list", 0 ],
        [ "Rescan", 10, "ms", "scan" ],
        [ "Back", 1, "" ] ] );
}

// level.ms_items -> one page, ends with Back
function ms_page( id, title )
{
    level.ms_items[ level.ms_items.size ] = [ "Back", 1, "" ];
    [[ level.zmm_add_page ]]( id, title, level.ms_items );
    level.ms_items = [];
}

// adds s to the types / props / fx list if new (GSC copies arrays, so it writes the level field)
function ms_add( which, s )
{
    if ( !isdefined( s ) || !isstring( s ) || s == "" || isdefined( level.ms_seen[ s ] ) )
    {
        return 0;
    }
    level.ms_seen[ s ] = 1;
    if ( which == "t" )
    {
        level.ms_types[ level.ms_types.size ] = s;
    }
    else if ( which == "p" )
    {
        level.ms_props[ level.ms_props.size ] = s;
    }
    else
    {
        level.ms_fx[ level.ms_fx.size ] = s;
    }
    return 1;
}
