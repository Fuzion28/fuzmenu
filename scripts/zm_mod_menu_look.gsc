// FuzMenu extension: Looks, the same way as Phantom. Operator skins (list by operator, random,
// cycle, my own operator), weapon bundles / blueprints of the held gun (next, previous, random,
// cycle, plain) and camo extras (random camo every second, remove camo).
// Skins and camos come from a loot scan: every loot ID through the game's loot lookup
// (namespace_952965bfef60cff8), once per match, in the background after the player is in.
// State on level / entity fields: Kronos GSC loses locals after calls and waits.
#using scripts\common\utility;
#using scripts\common\weapon;
// loot lookup (namespace_952965bfef60cff8): id <-> ref, public game script (same as zm_mod_menu)
#using script_1ade2fa7cae9593d;
// operator:: (namespace d0fc1cec1ab0327e), only links with this script
#using script_2dc447b1dd033a26;

#namespace zm_mod_menu_look;

autoexec lk_init()
{
    if ( !utility::iszm() )
    {
        return;
    }
    level thread lk_wait_menu();
}

function lk_wait_menu()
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
    level.zmm_ext[ "lk" ] = &lk_run;
    level.zmm_ext_on[ "lk" ] = &lk_on;

    [[ level.zmm_insert_fn ]]( "Main", [ [ "Looks", 2, "LkMain" ] ], "Weapons" );
    [[ level.zmm_add_page ]]( "LkMain", "LOOKS", [
        [ "Operator skins", 2, "LkOps" ],
        [ "Random operator skin", 10, "lk", "skinrandom" ],
        [ "Random operator every second", 11, "lk", "skincycle" ],
        [ "My own operator", 10, "lk", "skinreset" ],
        [ "Weapon bundles (blueprints)", 2, "LkBund" ],
        [ "Camos", 2, "WeapCamo" ],
        [ "Back", 1, "" ] ] );
    [[ level.zmm_add_page ]]( "LkOps", "OPERATORS", [
        [ "Scanning... open again in a moment", 10, "lk", "none" ],
        [ "Back", 1, "" ] ] );
    [[ level.zmm_add_page ]]( "LkBund", "BUNDLES (HELD GUN)", [
        [ "Next bundle", 10, "lk", "bnext" ],
        [ "Previous bundle", 10, "lk", "bprev" ],
        [ "Random bundle", 10, "lk", "brandom" ],
        [ "Random bundle every second", 11, "lk", "bcycle" ],
        [ "Plain version", 10, "lk", "bplain" ],
        [ "Back", 1, "" ] ] );
    [[ level.zmm_insert_fn ]]( "WeapCamo", [
        [ "Random camo every second", 11, "lk", "camocycle" ],
        [ "Remove camo", 10, "lk", "camonone" ] ] );

    nengine_store_load( "fuzlook", "look" );
    level thread lk_keep_loop();
    while ( !isdefined( level.players ) || level.players.size < 1 )
    {
        wait 1;
    }
    wait 6;
    lk_scan();
    lk_build_pages();
}

function lk_on( what )
{
    if ( what == "skincycle" )
    {
        return istrue( self.lk_skincyc );
    }
    if ( what == "camocycle" )
    {
        return istrue( self.lk_camocyc );
    }
    return istrue( self.lk_bcyc );
}

function lk_run( what )
{
    if ( what == "none" )
    {
        return;
    }
    if ( getsubstr( what, 0, 5 ) == "skin " )
    {
        self lk_apply_skin( int( getsubstr( what, 5, what.size ) ) );
        if ( self.lk_applied )
        {
            nengine_store_set( "fuzlook", "skin", self.lk_skin_id );
            nengine_store_save( "fuzlook", "look" );
        }
        self [[ level.zmm_notify_fn ]]( "Operator skin", self.lk_applied );
        return;
    }
    if ( what == "skinrandom" )
    {
        if ( !istrue( level.lk_ready ) || level.lk_skin_ids.size == 0 )
        {
            self [[ level.zmm_notify_fn ]]( "Skins still scanning", 0 );
            return;
        }
        self lk_run( "skin " + level.lk_skin_ids[ randomint( level.lk_skin_ids.size ) ] );
        return;
    }
    if ( what == "skinreset" )
    {
        nengine_store_set( "fuzlook", "skin", 0 );
        nengine_store_save( "fuzlook", "look" );
        self.lk_skincyc = 0;
        if ( isdefined( self.lk_orig_skin ) && self.lk_orig_skin > 0 )
        {
            self lk_apply_skin( self.lk_orig_skin );
        }
        self [[ level.zmm_notify_fn ]]( "My own operator", 1 );
        return;
    }
    if ( what == "skincycle" )
    {
        self.lk_skincyc = !istrue( self.lk_skincyc );
        if ( self.lk_skincyc )
        {
            self thread lk_skincycle_loop();
        }
        self [[ level.zmm_notify_fn ]]( "Random operator every second", 1 );
        return;
    }
    if ( what == "camonone" )
    {
        self.lk_camo_ref = "camo_none";
        self thread lk_camo_worker();
        return;
    }
    if ( what == "camocycle" )
    {
        self.lk_camocyc = !istrue( self.lk_camocyc );
        if ( self.lk_camocyc )
        {
            self thread lk_camocycle_loop();
        }
        self [[ level.zmm_notify_fn ]]( "Random camo every second", 1 );
        return;
    }
    if ( what == "bcycle" )
    {
        self.lk_bcyc = !istrue( self.lk_bcyc );
        if ( self.lk_bcyc )
        {
            self thread lk_bundlecycle_loop();
        }
        self [[ level.zmm_notify_fn ]]( "Random bundle every second", 1 );
        return;
    }
    if ( what == "bplain" )
    {
        self.lk_bvar = 0;
        self thread lk_bundle_worker();
        return;
    }
    // next / previous / random bundle of the held gun
    if ( self lk_bundle_scan() == 0 )
    {
        self [[ level.zmm_notify_fn ]]( "This gun has no bundles", 0 );
        return;
    }
    if ( what == "brandom" )
    {
        self.lk_bidx = randomint( self.lk_bvars.size );
    }
    else if ( !isdefined( self.lk_bidx ) )
    {
        self.lk_bidx = what == "bnext" ? 0 : self.lk_bvars.size - 1;
    }
    else
    {
        self.lk_bidx = ( self.lk_bidx + ( what == "bnext" ? 1 : -1 ) + self.lk_bvars.size ) % self.lk_bvars.size;
    }
    self.lk_bvar = self.lk_bvars[ self.lk_bidx ];
    self iprintln( "Bundle " + ( self.lk_bidx + 1 ) + "/" + self.lk_bvars.size );
    self thread lk_bundle_worker();
}

// ---------------------------------------------------------------- loot scan (as Phantom)

// every loot ID up to 140000: camos (camo_*) and operator skins (*_pl_*_skin the engine accepts)
function lk_scan()
{
    if ( isdefined( level.lk_scanned ) )
    {
        return;
    }
    level.lk_scanned = 1;
    level.lk_p = level.players[ 0 ];
    level.lk_ops = [];
    level.lk_op_skins = [];
    level.lk_skin_ids = [];
    level.lk_camo_ids = [];
    for ( level.lk_i = 1; level.lk_i <= 140000; level.lk_i++ )
    {
        level.lk_r = namespace_952965bfef60cff8::function_f54ecb89dfab8e8c( level.lk_i );
        if ( isstring( level.lk_r ) && level.lk_r != "" )
        {
            if ( getsubstr( level.lk_r, 0, 5 ) == "camo_" && level.lk_camo_ids.size < 3000 )
            {
                level.lk_camo_ids[ level.lk_camo_ids.size ] = level.lk_i;
            }
            else if ( issubstr( level.lk_r, "_pl_" ) && getsubstr( level.lk_r, level.lk_r.size - 5, level.lk_r.size ) == "_skin" )
            {
                lk_add_skin( level.lk_i, level.lk_r );
            }
        }
        if ( level.lk_i % 2000 == 0 )
        {
            waitframe();
        }
    }
    level.lk_ready = 1;
}

function lk_add_skin( id, r )
{
    if ( isdefined( level.lk_p ) && !level.lk_p function_41d9b8754a37a071( r ) )
    {
        return;
    }
    level.lk_op = lk_op_of( r );
    level.lk_k = -1;
    for ( level.lk_j = 0; level.lk_j < level.lk_ops.size; level.lk_j++ )
    {
        if ( level.lk_ops[ level.lk_j ] == level.lk_op )
        {
            level.lk_k = level.lk_j;
            break;
        }
    }
    if ( level.lk_k < 0 )
    {
        level.lk_k = level.lk_ops.size;
        level.lk_ops[ level.lk_k ] = level.lk_op;
        level.lk_op_skins[ level.lk_k ] = [];
    }
    level.lk_op_skins[ level.lk_k ][ level.lk_op_skins[ level.lk_k ].size ] = id;
    level.lk_skin_ids[ level.lk_skin_ids.size ] = id;
}

// one page per operator, then the operator list
function lk_build_pages()
{
    level.lk_list = [];
    for ( level.lk_o = 0; level.lk_o < level.lk_ops.size; level.lk_o++ )
    {
        level.lk_items = [];
        level.lk_sk = level.lk_op_skins[ level.lk_o ];
        for ( level.lk_s = 0; level.lk_s < level.lk_sk.size; level.lk_s++ )
        {
            level.lk_items[ level.lk_items.size ] = [ lk_skin_label( namespace_952965bfef60cff8::function_f54ecb89dfab8e8c( level.lk_sk[ level.lk_s ] ) ), 10, "lk", "skin " + level.lk_sk[ level.lk_s ] ];
        }
        level.lk_items[ level.lk_items.size ] = [ "Back", 1, "" ];
        level.lk_name = lk_op_label( level.lk_ops[ level.lk_o ] );
        [[ level.zmm_add_page ]]( "LkOp" + level.lk_o, toupper( level.lk_name ), level.lk_items );
        level.lk_list[ level.lk_list.size ] = [ level.lk_name + " (" + level.lk_sk.size + ")", 2, "LkOp" + level.lk_o ];
        if ( level.lk_o % 10 == 9 )
        {
            waitframe();
        }
    }
    if ( level.lk_list.size == 0 )
    {
        level.lk_list[ 0 ] = [ "No operator skins found", 10, "lk", "none" ];
    }
    level.lk_list[ level.lk_list.size ] = [ "Back", 1, "" ];
    [[ level.zmm_add_page ]]( "LkOps", "OPERATORS (" + level.lk_ops.size + ")", level.lk_list );
}

// operator ref of a skin: name up to the part after "pl" (sat_usa_pl_red_proto_skin -> sat_usa_pl_red)
function lk_op_of( r )
{
    level.lk_t = strtok( r, "_" );
    level.lk_str = "";
    for ( level.lk_n = 0; level.lk_n < level.lk_t.size; level.lk_n++ )
    {
        if ( level.lk_str != "" )
        {
            level.lk_str = level.lk_str + "_";
        }
        level.lk_str = level.lk_str + level.lk_t[ level.lk_n ];
        if ( level.lk_n > 0 && level.lk_t[ level.lk_n - 1 ] == "pl" )
        {
            return level.lk_str;
        }
    }
    return level.lk_str;
}

// "Rose - hive" style label
function lk_skin_label( r )
{
    level.lk_lop = lk_op_of( r );
    level.lk_lt = strtok( level.lk_lop, "_" );
    level.lk_lname = lk_cap( level.lk_lt[ level.lk_lt.size - 1 ] );
    level.lk_lrest = "";
    if ( r.size - 5 > level.lk_lop.size + 1 )
    {
        level.lk_lrest = " - " + lk_spaces( getsubstr( r, level.lk_lop.size + 1, r.size - 5 ) );
    }
    return level.lk_lname + level.lk_lrest + ( getsubstr( r, 0, 4 ) == "t10_" ? " (BO6)" : "" );
}

function lk_op_label( op )
{
    level.lk_ot = strtok( op, "_" );
    return lk_cap( level.lk_ot[ level.lk_ot.size - 1 ] ) + ( getsubstr( op, 0, 4 ) == "t10_" ? " (BO6)" : "" );
}

function lk_cap( w )
{
    if ( w.size == 0 )
    {
        return w;
    }
    return toupper( getsubstr( w, 0, 1 ) ) + getsubstr( w, 1, w.size );
}

function lk_spaces( w )
{
    level.lk_wt = strtok( w, "_" );
    level.lk_ws = "";
    for ( level.lk_wi = 0; level.lk_wi < level.lk_wt.size; level.lk_wi++ )
    {
        level.lk_ws = level.lk_ws + ( level.lk_wi > 0 ? " " : "" ) + level.lk_wt[ level.lk_wi ];
    }
    return level.lk_ws;
}

// ---------------------------------------------------------------- operator skins

// self = player: apply skin by loot id; lk_applied = it took
function lk_apply_skin( id )
{
    self.lk_applied = 0;
    self.lk_skin_id = id;
    if ( !isdefined( self.operatorcustomization ) || !isdefined( self.operatorcustomization.skinref ) )
    {
        return;
    }
    if ( !isdefined( self.lk_orig_skin ) )
    {
        self.lk_orig_skin = namespace_952965bfef60cff8::function_fae2e7aa6e279966( self.operatorcustomization.skinref );
    }
    self.lk_sr = namespace_952965bfef60cff8::function_f54ecb89dfab8e8c( id );
    if ( !isstring( self.lk_sr ) || self.lk_sr == "" || !self function_41d9b8754a37a071( self.lk_sr ) )
    {
        return;
    }
    self operator::function_8a20b5520866f917( lk_op_of( self.lk_sr ), self.lk_sr );
    self.lk_applied = namespace_952965bfef60cff8::function_fae2e7aa6e279966( self.operatorcustomization.skinref ) == id;
}

// keeps the chosen skin after respawns and in new matches (store fuzlook / skin)
function lk_keep_loop()
{
    while ( true )
    {
        wait 2;
        level.lk_kid = int( nengine_store_get( "fuzlook", "skin" ) );
        if ( !isdefined( level.lk_kid ) || level.lk_kid <= 0 || !isdefined( level.players ) || level.players.size < 1 )
        {
            continue;
        }
        level.lk_kp = level.players[ 0 ];
        if ( istrue( level.lk_kp.lk_skincyc ) || !isalive( level.lk_kp ) || !isdefined( level.lk_kp.operatorcustomization ) || !isdefined( level.lk_kp.operatorcustomization.skinref ) )
        {
            continue;
        }
        if ( namespace_952965bfef60cff8::function_fae2e7aa6e279966( level.lk_kp.operatorcustomization.skinref ) != level.lk_kid )
        {
            level.lk_kp lk_apply_skin( level.lk_kid );
        }
    }
}

function lk_skincycle_loop()
{
    self endon( "disconnect" );
    self notify( "lk_skincyc" );
    self endon( "lk_skincyc" );
    while ( istrue( self.lk_skincyc ) )
    {
        if ( istrue( level.lk_ready ) && level.lk_skin_ids.size > 0 && isalive( self ) )
        {
            self lk_apply_skin( level.lk_skin_ids[ randomint( level.lk_skin_ids.size ) ] );
        }
        wait 1;
    }
}

// ---------------------------------------------------------------- camos

function lk_camocycle_loop()
{
    self endon( "disconnect" );
    self notify( "lk_camocyc" );
    self endon( "lk_camocyc" );
    while ( istrue( self.lk_camocyc ) )
    {
        if ( istrue( level.lk_ready ) && level.lk_camo_ids.size > 0 && isalive( self ) && !istrue( self.lk_busy ) )
        {
            self.lk_camo_ref = namespace_952965bfef60cff8::function_f54ecb89dfab8e8c( level.lk_camo_ids[ randomint( level.lk_camo_ids.size ) ] );
            self thread lk_camo_worker();
        }
        wait 1;
    }
}

// self = player: held gun rebuilt with camo lk_camo_ref and swapped in
function lk_camo_worker()
{
    if ( istrue( self.lk_busy ) )
    {
        return;
    }
    self.lk_busy = 1;
    self.lk_cg = self getcurrentweapon();
    if ( isdefined( self.lk_cg ) && !isnullweapon( self.lk_cg ) )
    {
        self.lk_cn = self.lk_cg withcamo( self.lk_camo_ref );
        self lk_swap();
    }
    self.lk_busy = 0;
}

// self = player: swap lk_cg for lk_cn once its view model is loaded (as Phantom)
function lk_swap()
{
    if ( !isdefined( self.lk_cn ) || isnullweapon( self.lk_cn ) )
    {
        return;
    }
    self loadweaponsforplayer( [ self.lk_cn ], 1 );
    for ( self.lk_ct = 0; self.lk_ct < 30; self.lk_ct++ )
    {
        if ( self hasloadedviewweapons( [ self.lk_cn ] ) )
        {
            break;
        }
        wait 0.1;
    }
    self takeweapon( self.lk_cg );
    wait 0.1;
    self giveweapon( self.lk_cn, undefined, 0, -1, 0 );
    self assignweaponprimaryslot( self.lk_cn );
    self switchtoweapon( self.lk_cn );
    self givemaxammo( self.lk_cn );
}

// ---------------------------------------------------------------- bundles

// self = player: variant numbers 1..60 of the held gun that have a bundle -> self.lk_bvars
function lk_bundle_scan()
{
    self.lk_bvars = [];
    self.lk_bg = self getcurrentweapon();
    if ( !isdefined( self.lk_bg ) || isnullweapon( self.lk_bg ) )
    {
        return 0;
    }
    self.lk_broot = weapon::function_f541f60718130d5d( self.lk_bg );
    if ( !isdefined( self.lk_broot ) )
    {
        return 0;
    }
    // same gun as last scan: keep the index for next / previous
    if ( !isdefined( self.lk_bscan_root ) || !( self.lk_bscan_root == self.lk_broot ) )
    {
        self.lk_bidx = undefined;
    }
    self.lk_bscan_root = self.lk_broot;
    self.lk_bkey = weapon::function_9312097aa84e222d( self.lk_broot );
    self lk_blank_parts();
    // a real bundle: building the gun with that number stamps the number on the finished gun
    for ( self.lk_bi = 1; self.lk_bi <= 60; self.lk_bi++ )
    {
        self.lk_bx = weapon::function_2374da6f1b4fad4e( self.lk_bkey, self.lk_bi );
        self.lk_bw = weapon::function_5416d4273f081ce2( self.lk_broot, self.lk_batts, "camo_none", "none", self.lk_bi, self.lk_bvs, "charm_none", [ "sticker_none", "sticker_none", "sticker_none", "sticker_none", "sticker_none" ], undefined, undefined, undefined, self.lk_bx );
        if ( isdefined( self.lk_bw ) && !isnullweapon( self.lk_bw ) && isdefined( self.lk_bw.variantid ) && self.lk_bw.variantid == self.lk_bi )
        {
            self.lk_bvars[ self.lk_bvars.size ] = self.lk_bi;
        }
    }
    return self.lk_bvars.size;
}

function lk_blank_parts()
{
    self.lk_batts = [];
    self.lk_bvs = [];
    for ( self.lk_bj = 0; self.lk_bj < 16; self.lk_bj++ )
    {
        self.lk_batts[ self.lk_bj ] = "none";
        self.lk_bvs[ self.lk_bj ] = 0;
    }
}

// self = player: held gun rebuilt as bundle variant lk_bvar (0 = plain) and swapped in
function lk_bundle_worker()
{
    if ( istrue( self.lk_busy ) )
    {
        return;
    }
    self.lk_busy = 1;
    self.lk_cg = self getcurrentweapon();
    if ( isdefined( self.lk_cg ) && !isnullweapon( self.lk_cg ) )
    {
        self.lk_broot = weapon::function_f541f60718130d5d( self.lk_cg );
        self.lk_bb = undefined;
        if ( self.lk_bvar > 0 )
        {
            self.lk_bb = weapon::function_2374da6f1b4fad4e( weapon::function_9312097aa84e222d( self.lk_broot ), self.lk_bvar );
        }
        self lk_blank_parts();
        self.lk_cn = weapon::function_5416d4273f081ce2( self.lk_broot, self.lk_batts, "camo_none", "none", self.lk_bvar, self.lk_bvs, "charm_none", [ "sticker_none", "sticker_none", "sticker_none", "sticker_none", "sticker_none" ], undefined, undefined, undefined, self.lk_bb );
        self lk_swap();
    }
    self.lk_busy = 0;
}

function lk_bundlecycle_loop()
{
    self endon( "disconnect" );
    self notify( "lk_bcyc" );
    self endon( "lk_bcyc" );
    while ( istrue( self.lk_bcyc ) )
    {
        if ( isalive( self ) && !istrue( self.lk_busy ) && self lk_bundle_scan() > 0 )
        {
            self.lk_bvar = self.lk_bvars[ randomint( self.lk_bvars.size ) ];
            self thread lk_bundle_worker();
        }
        wait 1;
    }
}
