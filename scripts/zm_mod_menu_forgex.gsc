// FuzMenu extension: Forge tools, the same way as Phantom. Aim grab (aim at an object to pick it up,
// stop aiming to drop it), grab / copy the object you look at, place, rotate, closer / further,
// up / down, save copy (comes back every match), undo, hide / show an object, object info.
// Saved copies live in store fuzforge (p1..pN = "model x y z yaw pitch roll"), not in Phantom's
// sandbox store, so both menus installed never spawn the same prop twice.
// Map objects that were moved are not saved (they reset next match), as Phantom.
// State on level / entity fields: Kronos GSC loses locals after calls and waits.
#using scripts\common\utility;
// game outline system (namespace_ba924364166f1600), as Phantom
#using script_7af4b8f37e520205;

#namespace zm_mod_menu_forgex;

autoexec fx_init()
{
    if ( !utility::iszm() )
    {
        return;
    }
    level thread fx_wait_menu();
}

function fx_wait_menu()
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
    level.zmm_ext[ "fx" ] = &fx_run;
    level.zmm_ext_on[ "fx" ] = &fx_on;
    level.fx_saved = [];
    level.fx_saved_ents = [];

    [[ level.zmm_insert_fn ]]( "Forge", [ [ "Grab & copy map objects", 2, "FxTools" ] ] );
    [[ level.zmm_add_page ]]( "FxTools", "GRAB & COPY", [
        [ "Aim grab (aim to pick up)", 11, "fx", "aimgrab" ],
        [ "Grab object I look at", 10, "fx", "grab" ],
        [ "Copy object I look at", 10, "fx", "copy" ],
        [ "Place it", 10, "fx", "drop" ],
        [ "Save copy (every match)", 10, "fx", "save" ],
        [ "Rotate +15", 10, "fx", "rot 15" ],
        [ "Rotate -15", 10, "fx", "rot -15" ],
        [ "Rotate +90", 10, "fx", "rot 90" ],
        [ "Closer", 10, "fx", "dist -40" ],
        [ "Further", 10, "fx", "dist 40" ],
        [ "Up", 10, "fx", "up 20" ],
        [ "Down", 10, "fx", "up -20" ],
        [ "Undo (grab & copy)", 10, "fx", "undo" ],
        [ "Hide object I look at", 10, "fx", "hide" ],
        [ "Show hidden object again", 10, "fx", "unhide" ],
        [ "Object info", 10, "fx", "info" ],
        [ "Delete all saved copies", 10, "fx", "clear" ],
        [ "Back", 1, "" ] ] );

    nengine_store_load( "fuzforge", "props" );
    while ( !isdefined( level.players ) || level.players.size < 1 )
    {
        wait 1;
    }
    wait 2;
    fx_spawn_saved();
}

function fx_on( what )
{
    return istrue( self.fx_aim );
}

function fx_say( msg, ok )
{
    self iprintln( ( ok ? "" : "^1" ) + msg );
}

function fx_run( what )
{
    self.fx_w = strtok( what, " " );
    self.fx_a = self.fx_w[ 0 ];
    self.fx_v = self.fx_w.size > 1 ? float( self.fx_w[ 1 ] ) : 0;
    if ( self.fx_a == "aimgrab" )
    {
        self.fx_aim = !istrue( self.fx_aim );
        if ( self.fx_aim )
        {
            self fx_aim_start();
            self fx_say( "Aim grab ON: aim at an object to pick it up, stop aiming to drop it", 1 );
        }
        else
        {
            self fx_outline_clear();
            self fx_say( "Aim grab OFF", 1 );
        }
        return;
    }
    if ( self.fx_a == "grab" || self.fx_a == "copy" )
    {
        if ( isdefined( self.fx_held ) )
        {
            self fx_say( "Place what you're holding first", 0 );
            return;
        }
        self.fx_t = self fx_look();
        if ( !isdefined( self.fx_t ) )
        {
            self fx_say( "No movable object where you're looking", 0 );
            return;
        }
        if ( self.fx_a == "copy" )
        {
            if ( ( isdefined( self.fx_t.classname ) && self.fx_t.classname == "script_brushmodel" ) || !isdefined( self.fx_t.model ) || self.fx_t.model == "" || issubstr( self.fx_t.model, "*" ) )
            {
                self fx_say( "This object can't be copied (no model name)", 0 );
                return;
            }
            self.fx_new = spawn( "script_model", self.fx_t.origin );
            self.fx_new setmodel( self.fx_t.model );
            self.fx_new.angles = self.fx_t.angles;
            self.fx_new.fx_model = self.fx_t.model;
            self.fx_held = self.fx_new;
            self.fx_held_copy = 1;
        }
        else
        {
            self fx_remember_home( self.fx_t );
            self.fx_held = self.fx_t;
            self.fx_held_copy = 0;
        }
        self.fx_dist = distance( self geteye(), self.fx_held.origin );
        self.fx_dist = self.fx_dist < 80 ? 80 : ( self.fx_dist > 600 ? 600 : self.fx_dist );
        self.fx_zoff = 0;
        self fx_hold_start();
        self fx_say( self.fx_a == "copy" ? "Copied: look around to move it, then Place or Save" : "Grabbed: look around to move it, then Place", 1 );
        return;
    }
    if ( self.fx_a == "drop" )
    {
        if ( !isdefined( self.fx_held ) )
        {
            self fx_say( "You're not holding anything", 0 );
            return;
        }
        if ( self.fx_held_copy )
        {
            self.fx_last_copy = self.fx_held;
        }
        self.fx_held = undefined;
        self fx_say( self.fx_held_copy ? "Placed (gone next match unless you Save it)" : "Placed (map objects reset next match)", 1 );
        return;
    }
    if ( self.fx_a == "rot" || self.fx_a == "dist" || self.fx_a == "up" )
    {
        if ( !isdefined( self.fx_held ) )
        {
            self fx_say( "You're not holding anything", 0 );
            return;
        }
        if ( self.fx_a == "rot" )
        {
            self.fx_ang = ( self.fx_ang[ 0 ], self.fx_ang[ 1 ] + self.fx_v, self.fx_ang[ 2 ] );
        }
        else if ( self.fx_a == "dist" )
        {
            self.fx_dist = self.fx_dist + self.fx_v < 40 ? 40 : self.fx_dist + self.fx_v;
        }
        else
        {
            self.fx_zoff = self.fx_zoff + self.fx_v;
        }
        return;
    }
    if ( self.fx_a == "save" )
    {
        self fx_save();
        return;
    }
    if ( self.fx_a == "undo" )
    {
        self fx_undo();
        return;
    }
    if ( self.fx_a == "hide" )
    {
        self.fx_t = self fx_look();
        if ( !isdefined( self.fx_t ) )
        {
            self fx_say( "No object where you're looking", 0 );
            return;
        }
        self.fx_t hide();
        self.fx_t notsolid();
        self.fx_last_hidden = self.fx_t;
        self fx_say( "Object hidden (back next match)", 1 );
        return;
    }
    if ( self.fx_a == "unhide" )
    {
        if ( !isdefined( self.fx_last_hidden ) )
        {
            self fx_say( "Nothing hidden", 0 );
            return;
        }
        self.fx_last_hidden show();
        self.fx_last_hidden solid();
        self.fx_last_hidden = undefined;
        self fx_say( "Object back", 1 );
        return;
    }
    if ( self.fx_a == "info" )
    {
        self.fx_t = self fx_look();
        if ( !isdefined( self.fx_t ) )
        {
            self fx_say( "No object where you're looking", 0 );
            return;
        }
        self iprintlnbold( "" + self.fx_t.classname + ( isdefined( self.fx_t.model ) ? " " + self.fx_t.model : "" ) );
        return;
    }
    if ( self.fx_a == "clear" )
    {
        level.fx_n = fx_store_num( "n" );
        for ( level.fx_i = 1; level.fx_i <= level.fx_n; level.fx_i++ )
        {
            nengine_store_set( "fuzforge", "p" + level.fx_i, "" );
        }
        nengine_store_set( "fuzforge", "n", 0 );
        nengine_store_save( "fuzforge", "props" );
        foreach ( ent in level.fx_saved_ents )
        {
            if ( isdefined( ent ) )
            {
                ent delete();
            }
        }
        level.fx_saved = [];
        level.fx_saved_ents = [];
        self fx_say( "All saved copies deleted", 1 );
    }
}

function fx_remember_home( ent )
{
    if ( !isdefined( ent.fx_home ) )
    {
        ent.fx_home = ent.origin;
        ent.fx_home_ang = ent.angles;
    }
    self.fx_last_orig = ent;
}

function fx_hold_start()
{
    self.fx_ang = self.fx_held.angles;
    self.fx_pa0 = self getplayerangles();
    self.fx_yaw0 = self.fx_pa0[ 1 ];
    self thread fx_hold_loop();
}

// the movable object the player looks at (within 400 units, closest to the aim line), or undefined
function fx_look()
{
    self.fx_lk = undefined;
    self.fx_lk_bs = 0.96;
    self.fx_eye = self geteye();
    self.fx_f = anglestoforward( self getplayerangles() );
    level.fx_all = getentarray();
    for ( level.fx_j = 0; level.fx_j < level.fx_all.size; level.fx_j++ )
    {
        level.fx_e = level.fx_all[ level.fx_j ];
        if ( !isdefined( level.fx_e ) || !isdefined( level.fx_e.classname ) )
        {
            continue;
        }
        // script / brush models, plus any other map entity with a model (not players / AI)
        if ( level.fx_e.classname != "script_model" && level.fx_e.classname != "script_brushmodel" && level.fx_e.classname != "script_vehicle" && !issubstr( level.fx_e.classname, "scriptable_" ) )
        {
            if ( !isdefined( level.fx_e.model ) || level.fx_e.model == "" || isplayer( level.fx_e ) || isai( level.fx_e ) )
            {
                continue;
            }
        }
        if ( isdefined( self.fx_held ) && level.fx_e == self.fx_held )
        {
            continue;
        }
        level.fx_d = level.fx_e.origin - self.fx_eye;
        level.fx_len = length( level.fx_d );
        if ( level.fx_len < 20 || level.fx_len > 400 )
        {
            continue;
        }
        // near objects get a little extra angle
        level.fx_c = vectordot( level.fx_d, self.fx_f ) / level.fx_len + 30 / ( level.fx_len + 300 ) * 0.1;
        if ( level.fx_c > self.fx_lk_bs )
        {
            self.fx_lk_bs = level.fx_c;
            self.fx_lk = level.fx_e;
        }
    }
    return self.fx_lk;
}

// keeps the held object in front of the player (distance + height offset), turning with the player
function fx_hold_loop()
{
    self endon( "disconnect" );
    self notify( "fx_hold" );
    self endon( "fx_hold" );
    while ( isdefined( self.fx_held ) )
    {
        self.fx_pa = self getplayerangles();
        self.fx_hp = self geteye() + anglestoforward( self.fx_pa ) * self.fx_dist;
        self.fx_held.origin = ( self.fx_hp[ 0 ], self.fx_hp[ 1 ], self.fx_hp[ 2 ] - 50 + self.fx_zoff );
        self.fx_held.angles = ( self.fx_ang[ 0 ], self.fx_ang[ 1 ] + self.fx_pa[ 1 ] - self.fx_yaw0, self.fx_ang[ 2 ] );
        waitframe();
    }
}

// ---------------------------------------------------------------- saved copies

function fx_store_num( key )
{
    level.fx_sv = nengine_store_get( "fuzforge", key );
    if ( !isdefined( level.fx_sv ) || ( isstring( level.fx_sv ) && level.fx_sv == "" ) )
    {
        return 0;
    }
    return int( level.fx_sv );
}

function fx_store_str( key )
{
    level.fx_ss = nengine_store_get( "fuzforge", key );
    if ( !isdefined( level.fx_ss ) || !isstring( level.fx_ss ) )
    {
        return "";
    }
    return level.fx_ss;
}

function fx_vec( v )
{
    return int( v[ 0 ] ) + " " + int( v[ 1 ] ) + " " + int( v[ 2 ] );
}

// held copy (or the last placed copy) into the first free slot; it stays where it is
function fx_save()
{
    if ( isdefined( self.fx_held ) && !self.fx_held_copy )
    {
        self fx_say( "Map objects can't be saved: use Copy, then Save", 0 );
        return;
    }
    if ( isdefined( self.fx_held ) )
    {
        self.fx_sv_ent = self.fx_held;
        self.fx_held = undefined;
    }
    else
    {
        self.fx_sv_ent = self.fx_last_copy;
    }
    if ( !isdefined( self.fx_sv_ent ) || !isdefined( self.fx_sv_ent.fx_model ) )
    {
        self fx_say( "Copy something first", 0 );
        return;
    }
    level.fx_n = fx_store_num( "n" );
    level.fx_free = 0;
    for ( level.fx_i = 1; level.fx_i <= level.fx_n; level.fx_i++ )
    {
        if ( fx_store_str( "p" + level.fx_i ) == "" )
        {
            level.fx_free = level.fx_i;
            break;
        }
    }
    if ( level.fx_free == 0 )
    {
        level.fx_free = level.fx_n + 1;
        nengine_store_set( "fuzforge", "n", level.fx_free );
    }
    nengine_store_set( "fuzforge", "p" + level.fx_free, self.fx_sv_ent.fx_model + " " + fx_vec( self.fx_sv_ent.origin ) + " " + int( self.fx_sv_ent.angles[ 1 ] ) + " " + int( self.fx_sv_ent.angles[ 0 ] ) + " " + int( self.fx_sv_ent.angles[ 2 ] ) );
    nengine_store_save( "fuzforge", "props" );
    level.fx_saved[ level.fx_saved.size ] = level.fx_free;
    level.fx_saved_ents[ level.fx_saved_ents.size ] = self.fx_sv_ent;
    self.fx_last_copy = undefined;
    self fx_say( "Saved as prop " + level.fx_free + " (comes back every match)", 1 );
}

// match start: spawn every saved copy
function fx_spawn_saved()
{
    level.fx_n = fx_store_num( "n" );
    for ( level.fx_i = 1; level.fx_i <= level.fx_n; level.fx_i++ )
    {
        level.fx_p = strtok( fx_store_str( "p" + level.fx_i ), " " );
        if ( level.fx_p.size < 7 )
        {
            continue;
        }
        level.fx_ent = spawn( "script_model", ( float( level.fx_p[ 1 ] ), float( level.fx_p[ 2 ] ), float( level.fx_p[ 3 ] ) ) );
        level.fx_ent setmodel( level.fx_p[ 0 ] );
        level.fx_ent.angles = ( float( level.fx_p[ 5 ] ), float( level.fx_p[ 4 ] ), float( level.fx_p[ 6 ] ) );
        level.fx_ent.fx_model = level.fx_p[ 0 ];
        level.fx_saved_ents[ level.fx_saved_ents.size ] = level.fx_ent;
    }
}

// held object goes back / held copy is removed; else the last save of this match is removed;
// else the last grabbed map object goes back home
function fx_undo()
{
    if ( isdefined( self.fx_held ) )
    {
        self.fx_h = self.fx_held;
        self.fx_held = undefined;
        if ( self.fx_held_copy )
        {
            self.fx_h delete();
            self fx_say( "Copy removed", 1 );
            return;
        }
        self.fx_h.origin = self.fx_h.fx_home;
        self.fx_h.angles = self.fx_h.fx_home_ang;
        self fx_say( "Object put back", 1 );
        return;
    }
    if ( level.fx_saved.size > 0 )
    {
        level.fx_k = level.fx_saved[ level.fx_saved.size - 1 ];
        level.fx_saved[ level.fx_saved.size - 1 ] = undefined;
        nengine_store_set( "fuzforge", "p" + level.fx_k, "" );
        nengine_store_save( "fuzforge", "props" );
        level.fx_ent = level.fx_saved_ents[ level.fx_saved_ents.size - 1 ];
        level.fx_saved_ents[ level.fx_saved_ents.size - 1 ] = undefined;
        if ( isdefined( level.fx_ent ) )
        {
            level.fx_ent delete();
        }
        self fx_say( "Removed saved prop " + level.fx_k, 1 );
        return;
    }
    if ( isdefined( self.fx_last_orig ) && isdefined( self.fx_last_orig.fx_home ) )
    {
        self.fx_last_orig.origin = self.fx_last_orig.fx_home;
        self.fx_last_orig.angles = self.fx_last_orig.fx_home_ang;
        self.fx_last_orig = undefined;
        self fx_say( "Object put back", 1 );
        return;
    }
    self fx_say( "Nothing to undo", 0 );
}

// ---------------------------------------------------------------- aim grab (as Phantom)
// Aim with the menu closed at a movable object: it follows your aim; stop aiming: it stays there.
// The object you aim at / hold gets a rainbow outline. Mouse wheel while holding: closer / further.

function fx_aim_start()
{
    if ( istrue( self.fx_aim_started ) )
    {
        return;
    }
    self.fx_aim_started = 1;
    self notifyonplayercommand( "fx_ads_on", "+speed_throw" );
    self notifyonplayercommand( "fx_ads_on", "+toggleads_throw" );
    self notifyonplayercommand( "fx_ads_off", "-speed_throw" );
    self notifyonplayercommand( "fx_ads_off", "-toggleads_throw" );
    self notifyonplayercommand( "fx_wheel_up", "weapnext" );
    self notifyonplayercommand( "fx_wheel_up", "+weapnext_inventory" );
    self notifyonplayercommand( "fx_wheel_up", "invnext" );
    self notifyonplayercommand( "fx_wheel_dn", "weapprev" );
    self notifyonplayercommand( "fx_wheel_dn", "+weapprev_inventory" );
    self notifyonplayercommand( "fx_wheel_dn", "invprev" );
    self thread fx_ads_on_loop();
    self thread fx_ads_off_loop();
    self thread fx_wheel_loop( "fx_wheel_up", 40 );
    self thread fx_wheel_loop( "fx_wheel_dn", -40 );
    self thread fx_hover_loop();
}

function fx_menu_open()
{
    return isdefined( self.zmm ) && istrue( self.zmm.is_open );
}

function fx_ads_on_loop()
{
    self endon( "disconnect" );
    while ( true )
    {
        self waittill( "fx_ads_on" );
        if ( istrue( self.fx_aim ) && !self fx_menu_open() && !isdefined( self.fx_held ) )
        {
            self.fx_t = self fx_look();
            if ( isdefined( self.fx_t ) )
            {
                self fx_remember_home( self.fx_t );
                self.fx_held = self.fx_t;
                self.fx_held_copy = 0;
                self.fx_aim_holding = 1;
                self.fx_dist = distance( self geteye(), self.fx_held.origin );
                // hold point = eye + aim * distance, so no jump on pick-up
                self.fx_zoff = 50;
                self fx_hold_start();
            }
        }
    }
}

function fx_ads_off_loop()
{
    self endon( "disconnect" );
    while ( true )
    {
        self waittill( "fx_ads_off" );
        if ( istrue( self.fx_aim_holding ) && isdefined( self.fx_held ) )
        {
            self.fx_aim_holding = 0;
            self.fx_held = undefined;
        }
    }
}

function fx_wheel_loop( note, step )
{
    self endon( "disconnect" );
    while ( true )
    {
        self waittill( note );
        if ( isdefined( self.fx_held ) )
        {
            self.fx_dist = self.fx_dist + step < 40 ? 40 : self.fx_dist + step;
        }
    }
}

function fx_hover_loop()
{
    self endon( "disconnect" );
    level.fx_cols = [ "outline_nodepth_red", "outline_nodepth_orange", "outline_nodepth_yellow", "outline_nodepth_green", "outline_nodepth_cyan", "outline_nodepth_blue", "outline_nodepth_purple" ];
    while ( true )
    {
        if ( !istrue( self.fx_aim ) || self fx_menu_open() )
        {
            self fx_outline_clear();
        }
        else
        {
            self.fx_hov = isdefined( self.fx_held ) ? self.fx_held : self fx_look();
            if ( !isdefined( self.fx_hov ) )
            {
                self fx_outline_clear();
            }
            else
            {
                // own thread: a bad colour name only kills that call
                self thread fx_outline_set( self.fx_hov );
            }
        }
        wait 0.12;
    }
}

function fx_outline_set( ent )
{
    self.fx_ol_new = ent;
    self.fx_coli = isdefined( self.fx_coli ) ? ( self.fx_coli + 1 ) % level.fx_cols.size : 0;
    self fx_outline_clear();
    self.fx_ol_ent = self.fx_ol_new;
    self.fx_ol_id = namespace_ba924364166f1600::function_a274c8bc03853643( self.fx_ol_ent, self, level.fx_cols[ self.fx_coli ], "level_script" );
}

function fx_outline_clear()
{
    if ( isdefined( self.fx_ol_id ) && isdefined( self.fx_ol_ent ) )
    {
        namespace_ba924364166f1600::function_a41e6d627e1bfc9c( self.fx_ol_id, self.fx_ol_ent );
    }
    self.fx_ol_id = undefined;
    self.fx_ol_ent = undefined;
}
