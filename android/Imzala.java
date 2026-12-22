import com.android.apksig.ApkSigner;
import com.android.apksig.ApkVerifier;
import java.io.File;
import java.io.FileInputStream;
import java.nio.file.Files;
import java.security.KeyStore;
import java.security.PrivateKey;
import java.security.cert.X509Certificate;
import java.util.List;

/** APK'yı imzalar ve imzayı doğrular. */
public class Imzala {
    public static void main(String[] a) throws Exception {
        char[] pass = Files.readString(new File(a[1]).toPath()).trim().toCharArray(); KeyStore k = KeyStore.getInstance("PKCS12");
        try (FileInputStream in = new FileInputStream(a[0])) { k.load(in, pass); }
        ApkSigner.SignerConfig c = new ApkSigner.SignerConfig.Builder("KURSU", (PrivateKey) k.getKey("kursu", pass), List.of((X509Certificate) k.getCertificate("kursu"))).build();
        new ApkSigner.Builder(List.of(c)).setInputApk(new File(a[2])).setOutputApk(new File(a[3])).setMinSdkVersion(26).setV1SigningEnabled(false).setV2SigningEnabled(true).setV3SigningEnabled(true).build().sign();
        ApkVerifier.Result r = new ApkVerifier.Builder(new File(a[3])).setMinCheckedPlatformVersion(26).build().verify();
        System.out.println("imza: " + r.isVerified() + " v2: " + r.isVerifiedUsingV2Scheme() + " v3: " + r.isVerifiedUsingV3Scheme());
        r.getErrors().forEach(System.out::println); r.getWarnings().forEach(System.out::println); if (!r.isVerified()) System.exit(1);
    }
}
