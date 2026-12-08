use Modern::Perl;

use C4::Installer;
use C4::SIP::Sip::Configuration;
use Koha::Installer::Output qw(say_warning say_success);

return {
    bug_number  => "G1613",
    description => "Add no-block existing reserve status to SIP accounts",
    up          => sub {
        my ($args) = @_;
        my ( $dbh, $out ) = @$args{qw(dbh out)};

        return unless TableExists('sip_accounts');

        unless ( column_exists( 'sip_accounts', 'no_block_prevreserve_status' ) ) {
            $dbh->do(
                q{
                    ALTER TABLE sip_accounts
                    ADD COLUMN no_block_prevreserve_status varchar(10) DEFAULT NULL
                    AFTER login_id
                }
            );
            say_success( $out, "Added no_block_prevreserve_status to sip_accounts" );
        }

        my $SIPconfigFile = "/etc/koha/sipconfig.xml";
        unless ( -f $SIPconfigFile && -r $SIPconfigFile ) {
            say_warning( $out, "SIPconfig.xml unavailable; no-block reserve settings were not imported" );
            return;
        }

        my $SIPconfig = C4::SIP::Sip::Configuration->new($SIPconfigFile);
        my $update_account =
            $dbh->prepare(
            q{
                UPDATE sip_accounts
                SET no_block_prevreserve_status = ?
                WHERE login_id = ? AND no_block_prevreserve_status IS NULL
            }
            );

        for my $account ( values %{ $SIPconfig->{accounts} // {} } ) {
            my $status = $account->{no_block_prevreserve_status};
            next unless defined $status && $status =~ /\A(?:revert|cancel)\z/;
            next unless $account->{id};

            $update_account->execute( $status, $account->{id} );
        }
    },
};
